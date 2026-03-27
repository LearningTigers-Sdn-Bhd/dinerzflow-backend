# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Vouchers
        class RedeemsController < BaseController
          auth_mode :jwt_or_api_key
          before_action :set_restaurant

          def create
            authorize Voucher, :redeem?, policy_class: ::Restaurants::VoucherPolicy

            service = ::Vouchers::DistributionService.new(restaurant_id: @restaurant.id)
            result = service.redeem(
              public_id: params[:public_id],
              redeemer_id: current_user.id,
              original_amount: params[:original_price],
              final_amount: params[:final_price],
              discounted_amount: params[:discounted_price]
            )

            if result[:success]
              render_success(message: result[:message])
            else
              render_error(message: result[:message], status: :unprocessable_content)
            end
          end

          def verify
            authorize Voucher, :redeem?, policy_class: ::Restaurants::VoucherPolicy

            service = ::Vouchers::DistributionService.new(restaurant_id: @restaurant.id)
            result = service.verify(public_id: params[:id])

            if result[:success]
              render json: result, status: :ok
            else
              render_error(message: result[:message], status: :unprocessable_content)
            end
          end

          private

          def set_restaurant
            @restaurant = Restaurant.find_by(public_id: params[:restaurant_id]) ||
                          Restaurant.find_by(id: params[:restaurant_id])

            render_error(message: "Restaurant not found", status: :not_found) unless @restaurant
          end
        end
      end
    end
  end
end
