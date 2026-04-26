# frozen_string_literal: true

module Api
  module V2
    module Vouchers
      class RedemptionsController < BaseController
        def create
          customer_voucher = authorized_customer_vouchers_scope.includes(:voucher, :customer).find_by!(public_id: params[:id])
          authorize customer_voucher.voucher, :redeem?, policy_class: ::Restaurants::VoucherPolicy

          result = ::Vouchers::RedemptionService.new(authorized_restaurant_ids: [ customer_voucher.voucher.restaurant_id ]).redeem(
            identifier: customer_voucher.public_id,
            redeemer_id: current_user.id,
            original_amount: params[:original_amount],
            final_amount: params[:final_amount],
            discounted_amount: params[:discounted_amount]
          )

          if result[:success]
            redemption = customer_voucher.reload.redemptions.order(redeemed_at: :desc, created_at: :desc).first
            render_success(data: Api::V2::Vouchers::VoucherRedemptionSerializer.new(redemption).serializable_hash, status: :created)
          else
            render_error(message: result[:message], status: result[:message] == "Voucher not found." ? :not_found : :unprocessable_content)
          end
        end

        private

        def authorized_customer_vouchers_scope
          CustomerVoucher.joins(:voucher).where(vouchers: { restaurant_id: authorized_restaurant_ids })
        end
      end
    end
  end
end
