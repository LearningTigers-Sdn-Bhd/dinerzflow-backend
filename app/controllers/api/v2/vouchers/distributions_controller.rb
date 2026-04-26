# frozen_string_literal: true

module Api
  module V2
    module Vouchers
      class DistributionsController < BaseController
        def create
          require_restaurant!
          return if performed?

          authorize @restaurant.vouchers.new, :distribute?, policy_class: ::Restaurants::VoucherPolicy

          voucher_ids = Array(distribution_params[:voucher_ids]).compact_blank
          customer_ids = Array(distribution_params[:customer_ids]).compact_blank
          if voucher_ids.blank? || customer_ids.blank?
            return render_error(message: "voucher_ids and customer_ids are required.", status: :unprocessable_content)
          end

          result = ::Vouchers::DistributionService.new(restaurant_id: @restaurant.public_id).distribute_to_selected_customers(
            voucher_public_ids: voucher_ids,
            customer_public_ids: customer_ids
          )

          if result[:success]
            render_success(data: result.except(:success, :message))
          else
            render_error(message: result[:message], status: :unprocessable_content)
          end
        end

        private

        def distribution_params
          params.permit(:restaurant_id, voucher_ids: [], customer_ids: [])
        end
      end
    end
  end
end
