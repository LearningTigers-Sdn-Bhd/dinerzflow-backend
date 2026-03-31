# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Vouchers
        class CustomerVouchersController < Api::V1::BaseController
          auth_mode :jwt_or_api_key
          def index
            # Authorize based on the restaurant's vouchers
            restaurant = Restaurant.find_by(public_id: params[:restaurant_id]) || Restaurant.find(params[:restaurant_id])
            authorize restaurant.vouchers.new, :index?, policy_class: ::Restaurants::VoucherPolicy

            service = ::Vouchers::DistributionService.new(restaurant_id: restaurant.id)
            result = service.get_customer_vouchers(
              id: params[:id],
              public_id: params[:public_id],
              full_details: true
            )

            if result[:success]
              render json: result, status: :ok
            else
              render json: result, status: :unprocessable_content
            end
          end
        end
      end
    end
  end
end
