# frozen_string_literal: true

module Api
  module V2
    module Tables
      module Management
        class TablesController < Api::V2::Tables::BaseController
          before_action :set_restaurant
          before_action :set_reservation_config, only: [ :index ]
          before_action :set_table, only: [ :update, :destroy ]

          def index
            authorize Table, policy_class: ::Restaurants::TablePolicy

            scope = policy_scope(Table, policy_scope_class: ::Restaurants::TablePolicy::Scope)
                      .joins(:section)
                      .where(sections: { restaurant_id: @restaurant.id })
                      .includes(section: :restaurant)

            if params[:section_id].present?
              section = @restaurant.sections.find_by(public_id: params[:section_id])
              return render_error(message: "Section not found", status: :not_found) unless section

              scope = scope.where(section_id: section.id)
            end

            if params[:shift].present? && params[:date].blank?
              return render_error(message: "date param is required when shift is provided")
            end

            tables = scope.to_a
            if params[:date].present?
              render_success(data: tables.map { |table| table_status_payload(table, tables) })
            else
              render_success(data: Api::V2::Tables::TableSerializer.new(tables).serializable_hash)
            end
          rescue Date::Error
            render_error(message: "Invalid date format. Use YYYY-MM-DD")
          end

          def create
            section = section_from_param
            return if performed?

            table = section.tables.new(table_params)
            authorize table, policy_class: ::Restaurants::TablePolicy

            if table.save
              render_success(data: Api::V2::Tables::TableSerializer.new(table).serializable_hash, status: :created)
            else
              render_error(errors: table.errors)
            end
          end

          def update
            authorize @table, policy_class: ::Restaurants::TablePolicy

            attrs = table_params
            section_id = params.key?(:table) ? params.dig(:table, :section_id) : params[:section_id]
            if section_id.present?
              section = section_from_param
              return if performed?

              attrs[:section] = section
            end

            if @table.update(attrs)
              render_success(data: Api::V2::Tables::TableSerializer.new(@table.reload).serializable_hash)
            else
              render_error(errors: @table.errors)
            end
          end

          def destroy
            authorize @table, policy_class: ::Restaurants::TablePolicy

            if @table.reservations.where(status: [ :pending, :confirmed, :seated ]).exists?
              return render_error(message: "Cannot delete table with active reservations")
            end

            if PosOrder.open.where(table: @table).exists?
              return render_error(message: "Cannot delete table with an open POS order")
            end

            @table.destroy!
            render_success(data: { id: @table.id, deleted: true })
          end

          private

          def set_restaurant
            require_restaurant!
          end

          def set_table
            @table = policy_scope(Table, policy_scope_class: ::Restaurants::TablePolicy::Scope)
                       .joins(:section)
                       .where(sections: { restaurant_id: @restaurant.id })
                       .find(params[:id])
          end

          def section_from_param
            identifier = params.key?(:table) ? params.dig(:table, :section_id) : params[:section_id]
            section = @restaurant.sections.find_by(public_id: identifier)
            return section if section

            render_error(message: "Section not found", status: :not_found)
            nil
          end

          def table_params
            p = params.key?(:table) ? params.require(:table) : params
            p.permit(:restaurant_id, :section_id, :table_number, :capacity, :shape, :pos_x, :pos_y, :maintenance_status)
              .except(:restaurant_id, :section_id)
          end

          def set_reservation_config
            @config = reservation_config
          end

          def table_status_payload(table, all_tables)
            date = Date.parse(params[:date])
            day_range = restaurant_day_range_for(date)

            if params[:time].present?
              start_window = Time.zone.parse("#{params[:date]} #{params[:time]}")
              shift_data = reservation_config.shift_config(params[:shift])
              duration = shift_data ? shift_data[:duration_mins] : 90
              status_start = start_window
              status_end = start_window + duration.minutes
            else
              if params[:shift].present?
                shift_range = shift_time_range_for(date, params[:shift])
                return { id: table.id, error: "shift must be breakfast, lunch or dinner and properly configured" } unless shift_range

                status_start = shift_range.begin
                status_end = shift_range.end
              else
                status_start = day_range.begin
                status_end = day_range.end
              end
            end

            reservations = Reservation.joins(:tables)
                                      .where(tables: { id: all_tables.map(&:id) })
                                      .where(start_time: utc_range_for(day_range))
                                      .where.not(status: [ :cancelled, :cleared ])
                                      .includes(:tables)

            table_reservations = reservations.select { |reservation| reservation.table_ids.include?(table.id) }
            overlapping = table_reservations.select { |reservation| reservation.start_time < status_end && reservation.end_time > status_start }

            status = if table.maintenance_status
              "maintenance"
            elsif overlapping.any? { |reservation| reservation.status == "seated" }
              "occupied"
            elsif overlapping.any? { |reservation| [ "pending", "confirmed" ].include?(reservation.status) }
              "reserved"
            else
              "available"
            end

            Api::V2::Tables::TableSerializer.new(table).serializable_hash.merge(
              status: status,
              active_reservations: table_reservations.map do |reservation|
                {
                  id: reservation.public_id,
                  start_time: reservation.start_time&.utc&.iso8601,
                  end_time: reservation.end_time&.utc&.iso8601,
                  status: reservation.status
                }
              end
            )
          end
        end
      end
    end
  end
end
