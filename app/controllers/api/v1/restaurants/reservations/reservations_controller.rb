# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Reservations
        class ReservationsController < BaseController
          include ShiftHelpers

          RESERVATION_CREATED_POINTS = 50
          RESERVATION_SEATED_POINTS = 100

          before_action :set_reservation, only: [ :show, :update, :destroy, :extend_duration ]
          before_action :set_reservation_config, only: [ :index, :create, :update ]

          def index
            authorize @restaurant, :index?, policy_class: ::Restaurants::ReservationPolicy

            # Use policy scope as the base (handles system-admin vs member visibility),
            # then narrow to this specific restaurant
            scope = policy_scope(
              Reservation,
              policy_scope_class: ::Restaurants::ReservationPolicy::Scope
            ).joins(customer: :restaurant).where(customers: { restaurant_id: @restaurant.id })

            if params[:shift].present? && params[:date].blank?
              render_error(message: "date param is required when shift is provided")
              return
            end

            # Filtering by date
            if params[:date].present?
              date = Date.parse(params[:date])
              day_range = restaurant_day_range_for(date)
              scope = scope.where(start_time: utc_range_for(day_range))

              if params[:shift].present?
                shift_range = shift_time_range_for(date, params[:shift])
                unless shift_range
                  render_error(message: "shift must be breakfast, lunch or dinner and properly configured")
                  return
                end

                scope = scope.where(start_time: utc_range_for(shift_range))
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
            unless validate_iso8601_with_offset!(value: params.dig(:reservation, :start_time), field: "reservation[start_time]")
              return
            end

            # First ensure customer belongs to this restaurant
            customer = @restaurant.customers.find_by(id: params[:reservation][:customer_id]) ||
                       @restaurant.customers.find_by(public_id: params[:reservation][:customer_id])

            unless customer
              render_error(message: "Customer not found for this restaurant")
              return
            end

            attrs = reservation_params.to_h.symbolize_keys
            attrs[:end_time] = @config.calculate_end_time(attrs[:start_time]) if attrs[:start_time].present?

            @reservation = Reservation.new(attrs.merge(customer: customer))
            authorize @reservation, policy_class: ::Restaurants::ReservationPolicy

            # Assign tables
            if params[:table_ids].present?
              tables = Table.where(id: params[:table_ids]).joins(:section).where(sections: { restaurant_id: @restaurant.id })
              @reservation.tables = tables
            end

            if @reservation.save
              award_reservation_points(@reservation, event: "reservation_created", points: RESERVATION_CREATED_POINTS, note: "Reservation created")
              render_success(data: reservation_payload(@reservation), status: :created)
            else
              render_error(errors: @reservation.errors.full_messages)
            end
          end

          def suggest_tables
            authorize @restaurant, :suggest_tables?, policy_class: ::Restaurants::ReservationPolicy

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

            unless validate_iso8601_with_offset!(value: params.dig(:reservation, :start_time), field: "reservation[start_time]")
              return
            end

            # Reassign tables if provided
            if params[:table_ids].present?
              tables = Table.where(id: params[:table_ids]).joins(:section).where(sections: { restaurant_id: @restaurant.id })
              @reservation.tables = tables
            end

            attrs = reservation_params.to_h.symbolize_keys
            attrs[:end_time] = @config.calculate_end_time(attrs[:start_time]) if attrs[:start_time].present?
            previous_status = @reservation.status

            if @reservation.update(attrs)
              if previous_status != "seated" && @reservation.seated?
                award_reservation_points(@reservation, event: "reservation_seated", points: RESERVATION_SEATED_POINTS, note: "Reservation seated")
              end

              render_success(data: reservation_payload(@reservation))
            else
              render_error(errors: @reservation.errors.full_messages)
            end
          end

          def extend_duration
            authorize @reservation, policy_class: ::Restaurants::ReservationPolicy

            additional_minutes = params[:additional_minutes].to_i
            if additional_minutes <= 0
              render_error(message: "Additional minutes must be a positive number")
              return
            end

            new_end_time = @reservation.end_time + additional_minutes.minutes

            if @reservation.update(end_time: new_end_time)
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

          def set_reservation
            @reservation = Reservation.joins(customer: :restaurant)
                                     .where(customers: { restaurant_id: @restaurant.id })
                                     .find_by(id: params[:id])

            unless @reservation
              render_error(message: "Reservation not found", status: :not_found)
              nil
            end
          end

          def reservation_params
            params.require(:reservation).permit(:party_size, :start_time, :status, :notes)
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
              start_time: reservation.start_time&.utc&.iso8601,
              end_time: reservation.end_time&.utc&.iso8601,
              status: reservation.status,
              notes: reservation.notes,
              tables: reservation.tables.map { |t| { id: t.id, table_number: t.table_number, section_id: t.section_id } },
              created_at: reservation.created_at&.utc&.iso8601,
              updated_at: reservation.updated_at&.utc&.iso8601
            }
          end

          def set_reservation_config
            @config = @restaurant.restaurant_features.find_by(feature: :table_reservation)&.feature_config ||
                      Features::TableReservationConfig.new({})
          end

          def award_reservation_points(reservation, event:, points:, note:)
            ::Customers::LoyaltyPointsService.new(customer: reservation.customer).earn_points_once(
              points: points,
              event: event,
              source: reservation,
              note: note,
              metadata: { "reservation_id" => reservation.id }
            )
          end
        end
      end
    end
  end
end
