# frozen_string_literal: true

module Vouchers
  class RedemptionChannel < ::ApplicationCable::Channel
    def subscribed
      # id is the public_id of the CustomerVoucher
      customer_voucher = CustomerVoucher.find_by(public_id: params[:id] || params[:public_id])

      if customer_voucher
        # We should ideally check if the current_user belongs to the restaurant
        # that owns this voucher.
        if current_user && current_user.restaurants.include?(customer_voucher.voucher.restaurant)
          stream_from "voucher_redemption_#{customer_voucher.public_id}"
        else
          reject
        end
      else
        reject
      end
    end

    def unsubscribed
      # Any cleanup when channel is unsubscribed
    end
  end
end
