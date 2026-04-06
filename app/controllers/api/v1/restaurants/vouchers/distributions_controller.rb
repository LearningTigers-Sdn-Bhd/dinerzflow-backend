# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Vouchers
        class DistributionsController < BaseController
          auth_mode :jwt_or_api_key
          before_action :set_restaurant

          def distribute
            authorize @restaurant.vouchers.new, :distribute?, policy_class: ::Restaurants::VoucherPolicy

            voucher_ids  = Array(params[:voucher_ids]).map(&:presence).compact
            customer_ids = Array(params[:customer_ids]).map(&:presence).compact

            if voucher_ids.blank? || customer_ids.blank?
              return render json: { success: false, message: "voucher_ids and customer_ids are required." },
                            status: :unprocessable_content
            end

            service = ::Vouchers::DistributionService.new(restaurant_id: @restaurant.id)
            result  = service.distribute_to_selected_customers(
              voucher_public_ids: voucher_ids,
              customer_public_ids: customer_ids
            )

            render json: result, status: result[:success] ? :ok : :unprocessable_content
          end
        end
      end
    end
  end
end
