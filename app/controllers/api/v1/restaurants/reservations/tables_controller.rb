# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Reservations
        class TablesController < BaseController
          SHIFT_RANGES = {
            "lunch" => [ 11, 0, 0, 16, 59, 59 ],
            "dinner" => [ 17, 0, 0, 23, 59, 59 ]
          }.freeze

          before_action :set_restaurant
          before_action :set_section
          before_action :set_table, only: [ :update, :destroy ]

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
              # Find all reservations for these tables on this date
              reservations = Reservation.joins(:tables)
                                       .where(tables: { section_id: @section.id })
                                       .where(start_time: date.beginning_of_day..date.end_of_day)
                                       .where.not(status: [ :cancelled, :cleared ]) # ignore inactive ones
                                       .includes(:tables)

              if params[:shift].present?
                shift_range = shift_time_range_for(date, params[:shift])
                unless shift_range
                  render_error(message: "shift must be lunch or dinner")
                  return
                end

                reservations = reservations.where(start_time: shift_range)
              end

              data = @tables.map do |table|
                table_res = reservations.select { |r| r.table_ids.include?(table.id) }

                # Simple derived status
                status = if table.maintenance_status
                           "maintenance"
                elsif table_res.any? { |r| r.status == "seated" }
                           "occupied"
                elsif table_res.any? { |r| [ "pending", "confirmed" ].include?(r.status) }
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

            render_error(message: "Restaurant not found", status: :not_found) unless @restaurant
          end

          def set_section
            @section = @restaurant.sections.find_by(public_id: params[:section_id]) ||
                       @restaurant.sections.find_by(id: params[:section_id])

            render_error(message: "Section not found", status: :not_found) unless @section
          end

          def set_table
            @table = @section.tables.find_by(id: params[:id])

            render_error(message: "Table not found", status: :not_found) unless @table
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

          def shift_time_range_for(date, shift)
            values = SHIFT_RANGES[shift]
            return nil unless values

            Time.zone.local(date.year, date.month, date.day, values[0], values[1], values[2])..
              Time.zone.local(date.year, date.month, date.day, values[3], values[4], values[5])
          end
        end
      end
    end
  end
end
