# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Reservations
        class ReservationsController < BaseController
          before_action :set_restaurant
          before_action :set_reservation, only: [ :show, :update, :destroy ]
          before_action :set_reservation_config, only: [ :index ]

          def index
            authorize Reservation, policy_class: ::Restaurants::ReservationPolicy

            # Joins to filter by restaurant and section
            scope = Reservation.joins(customer: :restaurant).where(customers: { restaurant_id: @restaurant.id })

            if params[:shift].present? && params[:date].blank?
              render_error(message: "date param is required when shift is provided")
              return
            end

            # Filtering by date
            if params[:date].present?
              date = Date.parse(params[:date])
              scope = scope.where(start_time: date.beginning_of_day..date.end_of_day)

              if params[:shift].present?
                shift_range = shift_time_range_for(date, params[:shift])
                unless shift_range
                  render_error(message: "shift must be breakfast, lunch or dinner and properly configured")
                  return
                end

                scope = scope.where(start_time: shift_range)
              end
            end

            # Filtering by section
            if params[:section_id].present?
              section = @restaurant.sections.find_by(public_id: params[:section_id]) ||
                        @restaurant.sections.find_by(id: params[:section_id])

              if section
                scope = scope.joins(:tables).where(tables: { section_id: section.id }).distinct
              else
                scope = scope.none
              end
            end

            @reservations = scope.includes(:customer, :tables)

            render_success(data: @reservations.map { |r| reservation_payload(r) })
          rescue Date::Error
            render_error(message: "Invalid date format. Use YYYY-MM-DD")
          end

          def show
            authorize @reservation, policy_class: ::Restaurants::ReservationPolicy
            render_success(data: reservation_payload(@reservation))
          end

          def create
            # First ensure customer belongs to this restaurant
            customer = @restaurant.customers.find_by(id: params[:reservation][:customer_id]) ||
                       @restaurant.customers.find_by(public_id: params[:reservation][:customer_id])

            unless customer
              render_error(message: "Customer not found for this restaurant")
              return
            end

            @reservation = Reservation.new(reservation_params.merge(customer: customer))
            authorize @reservation, policy_class: ::Restaurants::ReservationPolicy

            # Assign tables
            if params[:table_ids].present?
              tables = Table.where(id: params[:table_ids]).joins(:section).where(sections: { restaurant_id: @restaurant.id })
              @reservation.tables = tables
            end

            if @reservation.save
              render_success(data: reservation_payload(@reservation), status: :created)
            else
              render_error(errors: @reservation.errors.full_messages)
            end
          end

          def suggest_tables
            authorize Reservation, policy_class: ::Restaurants::ReservationPolicy

            service = AutoReservationService.new(restaurant_id: @restaurant.id)
            # We reuse the auto_book logic but don't save. 
            # However, auto_book currently creates the reservation. 
            # Let's add a specialized method to the service or just call the find logic.
            # For simplicity, I will implement the suggestion logic here or call a new service method.
            
            result = service.suggest_tables(
              date: params[:date],
              shift: params[:shift],
              time: params[:time],
              party_size: params[:party_size].to_i
            )

            if result[:success]
              render_success(data: { table_ids: result[:table_ids] })
            else
              render_error(message: result[:message])
            end
          end

          def update
            authorize @reservation, policy_class: ::Restaurants::ReservationPolicy

            # Reassign tables if provided
            if params[:table_ids].present?
              tables = Table.where(id: params[:table_ids]).joins(:section).where(sections: { restaurant_id: @restaurant.id })
              @reservation.tables = tables
            end

            if @reservation.update(reservation_params)
              render_success(data: reservation_payload(@reservation))
            else
              render_error(errors: @reservation.errors.full_messages)
            end
          end

          def destroy
            authorize @reservation, policy_class: ::Restaurants::ReservationPolicy

            # Set status as cancelled instead of physical delete
            if @reservation.update(status: :cancelled)
              render_success(message: "Reservation cancelled successfully")
            else
              render_error(errors: @reservation.errors.full_messages)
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

          def set_reservation
            @reservation = Reservation.joins(customer: :restaurant)
                                     .where(customers: { restaurant_id: @restaurant.id })
                                     .find_by(id: params[:id])

            unless @reservation
              render_error(message: "Reservation not found", status: :not_found)
              return
            end
          end

          def reservation_params
            params.require(:reservation).permit(:party_size, :start_time, :end_time, :status, :notes)
          end

          def reservation_payload(reservation)
            {
              id: reservation.id,
              customer: {
                id: reservation.customer.id,
                name: reservation.customer.name,
                public_id: reservation.customer.public_id
              },
              party_size: reservation.party_size,
              start_time: reservation.start_time,
              end_time: reservation.end_time,
              status: reservation.status,
              notes: reservation.notes,
              tables: reservation.tables.map { |t| { id: t.id, table_number: t.table_number, section_id: t.section_id } },
              created_at: reservation.created_at,
              updated_at: reservation.updated_at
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
            # or just cap at 23 for Time.zone.local
            actual_start_hour = start_hour >= 24 ? 0 : start_hour

            # Adjust end_hour 24 to 23:59:59
            actual_end_hour = end_hour >= 24 ? 23 : end_hour
            actual_end_min = end_hour >= 24 ? 59 : 0
            actual_end_sec = end_hour >= 24 ? 59 : 0

            # If start_hour >= 24, it's effectively next day or midnight
            # But let's keep it simple for now as most shifts are same day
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
