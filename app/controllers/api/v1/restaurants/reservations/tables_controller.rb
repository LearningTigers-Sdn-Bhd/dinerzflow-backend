# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Reservations
        class TablesController < BaseController
          before_action :set_restaurant
          before_action :set_section
          before_action :set_table, only: [ :update, :destroy ]
          before_action :set_reservation_config, only: [ :index ]

          def index
            authorize Table, policy_class: ::Restaurants::TablePolicy

            @tables = @section.tables

            if params[:shift].present? && params[:date].blank?
              render_error(message: "date param is required when shift is provided")
              return
            end

            # Derived status if date is provided
            if params[:date].present?
              date = Date.parse(params[:date])

              # Base window for status check
              if params[:time].present?
                start_window = Time.zone.parse("#{params[:date]} #{params[:time]}")
                shift_data = @config&.shift_config(params[:shift])
                duration = shift_data ? shift_data[:duration_mins] : 90
                end_window = start_window + duration.minutes

                # Status window is specifically for that time
                status_start = start_window
                status_end   = end_window

                # Query reservations for this date
                reservations = Reservation.joins(:tables)
                                         .where(tables: { section_id: @section.id })
                                         .where(start_time: date.beginning_of_day..date.end_of_day)
                                         .where.not(status: [ :cancelled, :cleared ])
                                         .includes(:tables)
              else
                # Default behavior: status for the entire shift
                reservations = Reservation.joins(:tables)
                                         .where(tables: { section_id: @section.id })
                                         .where(start_time: date.beginning_of_day..date.end_of_day)
                                         .where.not(status: [ :cancelled, :cleared ])
                                         .includes(:tables)

                if params[:shift].present?
                  shift_range = shift_time_range_for(date, params[:shift])
                  unless shift_range
                    render_error(message: "shift must be breakfast, lunch or dinner and properly configured")
                    return
                  end
                  reservations = reservations.where(start_time: shift_range)
                  status_start = shift_range.begin
                  status_end   = shift_range.end
                else
                  status_start = date.beginning_of_day
                  status_end   = date.end_of_day
                end
              end

              data = @tables.map do |table|
                # Find reservations that overlap with our status window
                table_res = reservations.select { |r| r.table_ids.include?(table.id) }
                overlapping_res = table_res.select { |r| r.start_time < status_end && r.end_time > status_start }

                # Simple derived status
                status = if table.maintenance_status
                           "maintenance"
                elsif overlapping_res.any? { |r| r.status == "seated" }
                           "occupied"
                elsif overlapping_res.any? { |r| [ "pending", "confirmed" ].include?(r.status) }
                           "reserved"
                else
                           "available"
                end

                table_payload(table).merge(
                  status: status,
                  active_reservations: table_res.map { |r| { id: r.id, start_time: r.start_time, end_time: r.end_time, status: r.status } }
                )
              end
            else
              data = @tables.map { |t| table_payload(t) }
            end

            render_success(data: data)
          rescue Date::Error
            render_error(message: "Invalid date format. Use YYYY-MM-DD")
          end

          def create
            @table = @section.tables.new(table_params)
            authorize @table, policy_class: ::Restaurants::TablePolicy

            if @table.save
              render_success(data: table_payload(@table), status: :created)
            else
              render_error(errors: @table.errors.full_messages)
            end
          end

          def update
            authorize @table, policy_class: ::Restaurants::TablePolicy

            if @table.update(table_params)
              render_success(data: table_payload(@table))
            else
              render_error(errors: @table.errors.full_messages)
            end
          end

          def destroy
            authorize @table, policy_class: ::Restaurants::TablePolicy

            # Check for active reservations
            # 0:pending, 1:confirmed, 2:cancelled, 3:moved, 4:seated, 5:cleared
            active_reservations = @table.reservations.where(status: [ 0, 1, 4 ])

            if active_reservations.exists?
              render_error(message: "Cannot delete table with active reservations")
              return
            end

            if @table.destroy
              render_success(message: "Table deleted successfully")
            else
              render_error(errors: @table.errors.full_messages)
            end
          end

          private

          def set_restaurant
            @restaurant = Restaurant.find_by(public_id: params[:restaurant_id]) ||
                          Restaurant.find_by(id: params[:restaurant_id])

            unless @restaurant
              render_error(message: "Restaurant not found", status: :not_found)
              return
            end
          end

          def set_section
            @section = @restaurant.sections.find_by(public_id: params[:section_id]) ||
                       @restaurant.sections.find_by(id: params[:section_id])

            unless @section
              render_error(message: "Section not found", status: :not_found)
              return
            end
          end

          def set_table
            @table = @section.tables.find_by(id: params[:id])

            unless @table
              render_error(message: "Table not found", status: :not_found)
              return
            end
          end

          def table_params
            params.require(:table).permit(:table_number, :capacity, :shape, :pos_x, :pos_y, :maintenance_status)
          end

          def table_payload(table)
            {
              id: table.id,
              section_id: table.section_id,
              table_number: table.table_number,
              capacity: table.capacity,
              shape: table.shape,
              pos_x: table.pos_x,
              pos_y: table.pos_y,
              maintenance_status: table.maintenance_status,
              created_at: table.created_at,
              updated_at: table.updated_at
            }
          end

          def set_reservation_config
            @config = @restaurant.restaurant_features.find_by(feature: :table_reservation)&.feature_config
          end

          def shift_time_range_for(date, shift)
            return nil unless @config
            data = @config.shift_config(shift)
            return nil unless data

            # Use the start and end hours from config
            start_hour = data[:start_hour]
            end_hour = data[:end_hour]

            return nil if start_hour.nil? || end_hour.nil?

            # Adjust start_hour 24 to 0 (midnight next day)
            actual_start_hour = start_hour >= 24 ? 0 : start_hour

            # Adjust end_hour 24 to 23:59:59
            actual_end_hour = end_hour >= 24 ? 23 : end_hour
            actual_end_min = end_hour >= 24 ? 59 : 0
            actual_end_sec = end_hour >= 24 ? 59 : 0

            begin
              Time.zone.local(date.year, date.month, date.day, actual_start_hour, 0, 0)..
                Time.zone.local(date.year, date.month, date.day, actual_end_hour, actual_end_min, actual_end_sec)
            rescue ArgumentError
              nil
            end
          end
        end
      end
    end
  end
end
