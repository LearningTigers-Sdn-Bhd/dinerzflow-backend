# frozen_string_literal: true

require Rails.root.join('app/services/auto_reservation_service.rb')

module Api
  module V1
    module Restaurants
      module Reservations
        class WebhookReservationsController < Api::V1::BaseController
          skip_before_action :authenticate_user! # Webhook might not be authenticated yet

          def book_init
            service = ::AutoReservationService.new(restaurant_id: params[:restaurant_id])
            result = service.book_init(phone: params[:phone])

            render json: { exists: result[:exists] }, status: :ok
          end

          def auto_book
            service = ::AutoReservationService.new(restaurant_id: params[:restaurant_id])
            result = service.auto_book(
              customer_params: customer_params,
              reservation_params: reservation_params
            )

            if result[:success]
              render json: { message: result[:message], reservation: result[:reservation] }, status: :created
            else
              render json: { message: result[:message] }, status: :unprocessable_content
            end
          end

          def fetch
            service = ::AutoReservationService.new(restaurant_id: params[:restaurant_id])
            result = service.fetch_active_by_phone(params[:phone])

            if result[:success]
              render json: { data: result[:data] }, status: :ok
            else
              render json: { message: result[:message] }, status: :ok # Return 200 even if no data to handle message response
            end
          end

          def cancel
            service = ::AutoReservationService.new(restaurant_id: params[:restaurant_id])
            result = service.cancel_booking(params[:id])

            if result[:success]
              render json: { message: result[:message] }, status: :ok
            else
              render json: { message: result[:message] }, status: :unprocessable_content
            end
          end

          private

          def customer_params
            params.fetch(:customer, {}).permit(:name, :email, :phone)
          end

          def reservation_params
            params.require(:reservation).permit(:party_size, :date, :shift, :notes)
          end
        end
      end
    end
  end
end
