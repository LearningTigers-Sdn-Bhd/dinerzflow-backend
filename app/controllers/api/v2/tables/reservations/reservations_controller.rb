# frozen_string_literal: true

module Api
  module V2
    module Tables
      module Reservations
        class ReservationsController < BaseController
          before_action :set_restaurant
          before_action :set_reservation_config, only: [ :index, :create, :update ]
          before_action :set_reservation, only: [ :show, :update, :update_status ]

          def index
            authorize @restaurant, :index?, policy_class: ::Restaurants::ReservationPolicy

            scope = authorized_reservations_scope
            if params[:shift].present? && params[:date].blank?
              return render_error(message: "date param is required when shift is provided")
            end

            if params[:date].present?
              date = Date.parse(params[:date])
              day_range = restaurant_day_range_for(date)
              scope = scope.where(start_time: utc_range_for(day_range))

              if params[:shift].present?
                shift_range = shift_time_range_for(date, params[:shift])
                return render_error(message: "shift must be breakfast, lunch or dinner and properly configured") unless shift_range

                scope = scope.where(start_time: utc_range_for(shift_range))
              end
            end

            if params[:section_id].present?
              section = @restaurant.sections.find_by(public_id: params[:section_id])
              scope = section ? scope.joins(:tables).where(tables: { section_id: section.id }).distinct : scope.none
            end

            render_success(data: Api::V2::Tables::ReservationSerializer.new(scope.includes(:customer, :tables)).serializable_hash)
          rescue Date::Error
            render_error(message: "Invalid date format. Use YYYY-MM-DD")
          end

          def show
            authorize @reservation, policy_class: ::Restaurants::ReservationPolicy
            render_success(data: Api::V2::Tables::ReservationSerializer.new(@reservation).serializable_hash)
          end

          def create
            authorize @restaurant, :create?, policy_class: ::Restaurants::ReservationPolicy
            return unless valid_start_time?

            customer_id = params.key?(:reservation) ? params.dig(:reservation, :customer_id) : params[:customer_id]
            customer = @restaurant.customers.find_by(public_id: customer_id)
            return render_error(message: "Customer not found for this restaurant") unless customer

            attrs = reservation_params.to_h.symbolize_keys
            attrs[:end_time] = reservation_config.calculate_end_time(attrs[:start_time]) if attrs[:start_time].present?

            reservation = Reservation.new(attrs.merge(customer: customer))
            if params[:table_ids].present?
              reservation.tables = @restaurant.sections.joins(:tables).merge(Table.where(id: params[:table_ids])).flat_map(&:tables).uniq.select { |table| Array(params[:table_ids]).map(&:to_i).include?(table.id) }
            end

            if reservation.save
              award_reservation_points(reservation, :reservation_created, note: "Reservation created")
              render_success(data: Api::V2::Tables::ReservationSerializer.new(reservation.reload).serializable_hash, status: :created)
            else
              render_error(errors: reservation.errors)
            end
          end

          def update
            authorize @reservation, policy_class: ::Restaurants::ReservationPolicy
            return unless valid_start_time?

            if params[:table_ids].present?
              tables = Table.joins(:section).where(id: params[:table_ids], sections: { restaurant_id: @restaurant.id })
              @reservation.tables = tables
            end

            attrs = reservation_params.to_h.symbolize_keys
            attrs[:end_time] = reservation_config.calculate_end_time(attrs[:start_time]) if attrs[:start_time].present?
            previous_status = @reservation.status

            if @reservation.update(attrs)
              award_reservation_points(@reservation, :reservation_seated, note: "Reservation seated") if previous_status != "seated" && @reservation.seated?
              render_success(data: Api::V2::Tables::ReservationSerializer.new(@reservation.reload).serializable_hash)
            else
              render_error(errors: @reservation.errors)
            end
          end

        def update_status
          authorize @reservation, :update?, policy_class: ::Restaurants::ReservationPolicy
          p = params.key?(:reservation) ? params.require(:reservation) : params
          new_status = p.permit(:status)[:status]
            return render_error(message: "status is required", status: :bad_request) if new_status.blank?

            previous_status = @reservation.status
            if @reservation.update(status: new_status)
              award_reservation_points(@reservation, :reservation_seated, note: "Reservation seated") if previous_status != "seated" && @reservation.seated?
              render_success(data: Api::V2::Tables::ReservationSerializer.new(@reservation.reload).serializable_hash)
            else
              render_error(errors: @reservation.errors)
            end
          end

          private

          def set_restaurant
            require_restaurant!
          end

          def reservation_params
            p = params.key?(:reservation) ? params.require(:reservation) : params
            p.permit(:restaurant_id, :customer_id, :party_size, :start_time, :status, :notes)
              .except(:restaurant_id, :customer_id)
          end

          def valid_start_time?
            start_time = params.key?(:reservation) ? params.dig(:reservation, :start_time) : params[:start_time]
            return true if start_time.blank?

            validate_iso8601_with_offset!(value: start_time, field: "start_time")
          end

          def set_reservation_config
            @config = reservation_config
          end
        end
      end
    end
  end
end
