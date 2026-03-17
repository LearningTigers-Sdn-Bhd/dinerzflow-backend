# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Vouchers
        class DistributionsController < Api::V1::BaseController
          before_action :set_voucher, only: [:to_all]

          def to_all
            authorize @voucher, :index?, policy_class: ::Restaurants::VoucherPolicy
            
            service = ::Vouchers::DistributionService.new(restaurant_id: @voucher.restaurant_id)
            result = service.distribute_to_all_customers(voucher_code: @voucher.code)

            if result[:success]
              render json: result, status: :ok
            else
              render json: result, status: :unprocessable_content
            end
          end

          def all_to_all
            # Check permission for the restaurant's vouchers
            # We authorize using the restaurant since it's a bulk action for all vouchers
            restaurant = Restaurant.find_by(public_id: params[:restaurant_id]) || Restaurant.find(params[:restaurant_id])
            
            # Use a dummy voucher to authorize the action via VoucherPolicy
            authorize restaurant.vouchers.new, :index?, policy_class: ::Restaurants::VoucherPolicy
            
            service = ::Vouchers::DistributionService.new(restaurant_id: restaurant.id)
            result = service.distribute_all_to_all_customers

            if result[:success]
              render json: result, status: :ok
            else
              render json: result, status: :unprocessable_content
            end
          end

          private

          def set_voucher
            @voucher = Voucher.find_by!(public_id: params[:id])
          end
        end
      end
    end
  end
end
