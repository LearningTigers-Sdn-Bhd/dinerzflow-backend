# frozen_string_literal: true

module Api
  module V2
    module Vouchers
      class OwnershipChecksController < BaseController
        def index
          require_restaurant!
          return if performed?

          authorize @restaurant.vouchers.new, :ownership?, policy_class: ::Restaurants::VoucherPolicy

          voucher_ids = Array(params[:voucher_ids]).compact_blank
          vouchers = @restaurant.vouchers.where(public_id: voucher_ids)
          rows = CustomerVoucher.joins(:customer, :voucher).where(voucher: vouchers).pluck("customers.public_id", "vouchers.code")

          ownership = rows.each_with_object({}) do |(customer_public_id, voucher_code), hash|
            hash[customer_public_id] ||= []
            hash[customer_public_id] << voucher_code
          end

          render_success(data: { ownership: ownership })
        end
      end
    end
  end
end
