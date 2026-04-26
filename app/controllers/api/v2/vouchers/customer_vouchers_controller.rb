# frozen_string_literal: true

module Api
  module V2
    module Vouchers
      class CustomerVouchersController < BaseController
        def index
          require_restaurant!
          return if performed?

          authorize @restaurant.vouchers.new, :index?, policy_class: ::Restaurants::VoucherPolicy

          customer_public_id = params[:customer_public_id].presence || params[:customer_id].presence
          phone = params[:phone].presence
          if customer_public_id.blank? && phone.blank?
            return render_error(message: "customer_id, customer_public_id, or phone is required", status: :bad_request)
          end

          result = ::Vouchers::DistributionService.new(restaurant_id: @restaurant.public_id).get_customer_vouchers(
            phone: phone,
            public_id: customer_public_id,
            full_details: true
          )

          if result[:success]
            customer = @restaurant.customers.find_by!(public_id: result.dig(:customer, :public_id))
            customer_vouchers = customer.customer_vouchers.joins(:voucher)
                                      .includes(:voucher, :customer, :redemptions)
                                      .where(vouchers: { restaurant_id: @restaurant.id, lifecycle_state: "active", deleted_at: nil })
                                      .select(&:can_redeem?)

            render_success(
              data: {
                customer: result[:customer],
                vouchers: Api::V2::Vouchers::CustomerVoucherSerializer.new(customer_vouchers).serializable_hash
              }
            )
          else
            render_error(message: result[:message], status: :unprocessable_content)
          end
        end
      end
    end
  end
end
