# frozen_string_literal: true

require Rails.root.join('app/services/auto_reservation_service.rb')

module Api
  module V1
    module Webhooks
      class ReservationsController < Api::V1::BaseController
        skip_before_action :authenticate_user!

        def book_init
          service = ::AutoReservationService.new(restaurant_id: params[:restaurant_public_id])
          result = service.book_init(phone: params[:phone])

          render json: result, status: :ok
        end

        def auto_book
          service = ::AutoReservationService.new(restaurant_id: params[:restaurant_public_id])
          result = service.auto_book(
            customer_params: customer_params,
            reservation_params: reservation_params
          )

          if result[:success]
            render json: { success: true, message: result[:message], reservation: result[:reservation] }, status: :created
          else
            render json: { success: false, message: result[:message] }, status: :ok
          end
        end

        def fetch
          service = ::AutoReservationService.new(restaurant_id: params[:restaurant_public_id])
          result = service.fetch_active_by_phone(params[:phone])

          render json: result, status: :ok
        end

        def cancel
          service = ::AutoReservationService.new(restaurant_id: params[:restaurant_public_id])
          result = service.cancel_booking(params[:id])

          render json: result, status: :ok
        end

        private

        def customer_params
          params.fetch(:customer, {}).permit(:name, :email, :phone)
        end

        def reservation_params
          params.require(:reservation).permit(
            :party_size, :date, :shift, :notes, 
            :preferred_time, :breakfast_preferred_time, :lunch_preferred_time, :dinner_preferred_time
          )
        end
      end
    end
  end
end
