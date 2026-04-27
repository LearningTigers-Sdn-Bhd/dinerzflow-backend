# frozen_string_literal: true

module Api
  module V2
    module Webhooks
      class ReservationsController < BaseController
        before_action :ensure_table_reservation_enabled

        def reserve_table
          phone = params[:phone].to_s.strip
          return render_error(message: "phone is required", status: :bad_request) if phone.blank?

          customer = @restaurant.customers.find_by(phone: phone)
          return render_error(message: "Customer not found.", status: :not_found) unless customer

          result = reservation_service.auto_book(
            customer_params: { phone: phone },
            reservation_params: reservation_params
          )

          if result[:success]
            reservation = result[:reservation]
            render_success(data: {
              reservation: reservation_payload(reservation),
              message: result[:message]
            }, status: :created)
          else
            render_error(message: result[:message], status: :unprocessable_content)
          end
        end

        def index
          phone = params[:phone].to_s.strip
          return render_error(message: "phone is required", status: :bad_request) if phone.blank?

          customer = @restaurant.customers.find_by(phone: phone)
          return render_error(message: "Customer not found.", status: :not_found) unless customer

          reservations = customer.reservations.where(status: [ :pending, :confirmed, :seated ])
                                 .where("start_time >= ?", Time.current.beginning_of_day)
                                 .order(start_time: :asc)

          if reservations.blank?
            render_error(message: "It looks like you don't have any active bookings with us. We'd love to have you, so please feel free to make a new reservation!", status: :not_found)
          else
            render_success(data: reservations.map { |reservation| reservation_summary_payload(reservation) })
          end
        end

        def cancel_table
          reservation_id = params[:reservation_id].to_s.strip
          return render_error(message: "reservation_id is required", status: :bad_request) if reservation_id.blank?

          reservation = Reservation.joins(customer: :restaurant)
                                   .where(customers: { restaurant_id: @restaurant.id })
                                   .find_by(public_id: reservation_id)
          return render_error(message: "Reservation not found.", status: :not_found) unless reservation

          if reservation.update(status: :cancelled)
            start_str = reservation.start_time.strftime("%H:%M")
            date_str = reservation.start_time.strftime("%B %d, %Y")
            render_success(data: {
              reservation_id: reservation.public_id,
              message: "Your reservation for #{date_str} at #{start_str} has been successfully cancelled. We've updated our records and hope to see you again soon!"
            })
          else
            render_error(message: "We encountered an issue while trying to cancel your reservation. Please try again or contact us directly.", status: :unprocessable_content)
          end
        end

        private

        def reservation_service
          @reservation_service ||= ::AutoReservationService.new(restaurant_id: @restaurant.public_id)
        end

        def reservation_params
          params.permit(
            :party_size, :date, :shift, :notes,
            :preferred_time, :breakfast_preferred_time, :lunch_preferred_time, :dinner_preferred_time
          )
        end

        def reservation_payload(reservation)
          {
            id: reservation.public_id,
            party_size: reservation.party_size,
            status: reservation.status,
            start_time: reservation.start_time&.iso8601,
            end_time: reservation.end_time&.iso8601,
            notes: reservation.notes
          }
        end

        def reservation_summary_payload(reservation)
          {
            id: reservation.public_id,
            label: "#{reservation.start_time.strftime('%B %d, %Y')} : #{reservation.start_time.strftime('%H:%M')} - #{reservation.end_time.strftime('%H:%M')}",
            status: reservation.status
          }
        end
      end
    end
  end
end
