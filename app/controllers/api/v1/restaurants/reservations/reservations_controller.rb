# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Reservations
        class ReservationsController < BaseController
          SHIFT_RANGES = {
            "lunch" => [ 11, 0, 0, 16, 59, 59 ],
            "dinner" => [ 17, 0, 0, 23, 59, 59 ]
          }.freeze

          before_action :set_restaurant
          before_action :set_reservation, only: [ :show, :update, :destroy ]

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
                  render_error(message: "shift must be lunch or dinner")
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

            render_error(message: "Restaurant not found", status: :not_found) unless @restaurant
          end

          def set_reservation
            @reservation = Reservation.joins(customer: :restaurant)
                                     .where(customers: { restaurant_id: @restaurant.id })
                                     .find_by(id: params[:id])

            render_error(message: "Reservation not found", status: :not_found) unless @reservation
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
