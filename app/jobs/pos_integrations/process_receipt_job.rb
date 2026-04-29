# frozen_string_literal: true

module PosIntegrations
  class ProcessReceiptJob < ApplicationJob
    queue_as :default

    def perform(restaurant_id, brand, receipt_data)
      restaurant = Restaurant.find(restaurant_id)
      pos_feature = restaurant.restaurant_features.find_by(feature: :pos_system_integration)

      return unless ::PosIntegrations::FeatureGate.voucher_webhook_redemption_enabled?(restaurant)

      # We only care about sales for now
      return unless receipt_data["receipt_type"] == "SALE"

      # Some Loyverse payloads do not include `status`, but closed sales include payments.
      return unless finalized_sale?(receipt_data)

      receipt_id = receipt_data["receipt_id"] || receipt_data["id"] || receipt_data["receipt_number"]
      total_amount = (receipt_data["total_amount"] || receipt_data["total_money"]).to_f
      total_discount = receipt_data["total_discount"].to_f

      # Loyverse discount fields vary between webhook payloads.
      receipt_discounts = Array(receipt_data["discounts"] || receipt_data["total_discounts"])
      receipt_data["line_items"]&.each do |item|
        receipt_discounts.concat(Array(item["discounts"] || item["line_discounts"]))
      end

      receipt_discounts_by_id = receipt_discounts.each_with_object({}) do |discount, memo|
        discount_id = discount_id_for(discount)
        memo[discount_id] ||= discount if discount_id.present?
      end

      # Unique list of discount IDs applied to this receipt
      discount_ids = receipt_discounts_by_id.keys
      return if discount_ids.empty?

      # Find customer vouchers waiting for POS confirmation that match these discount IDs
      pending_vouchers = CustomerVoucher.joins(:voucher)
                                        .includes(:customer)
                                        .where(vouchers: { restaurant_id: restaurant_id })
                                        .where(lifecycle_state: CustomerVoucher::PENDING_POS_STATE)
                                        .where("pos_metadata->>'loyverse_discount_id' IN (?)", discount_ids)

      redemption_service = ::Vouchers::RedemptionService.new(authorized_restaurant_ids: [ restaurant_id ])

      pending_vouchers.each do |cv|
        # Calculate amounts for our record
        # Note: In a real scenario, we'd look for the SPECIFIC discount amount from the receipt
        # but for simplicity, we use the receipt's summary.
        specific_discount = receipt_discounts_by_id[cv.pos_metadata["loyverse_discount_id"]]
        discount_amount = discount_amount_for(specific_discount)

        result = redemption_service.finalize_redemption(
          cv,
          {
            original_amount: total_amount + total_discount,
            final_amount: total_amount,
            discounted_amount: discount_amount
          },
          loyverse_receipt_id: receipt_id
        )

        if result[:success]
          # 1. Broadcast success via Action Cable
          ActionCable.server.broadcast(
            "voucher_redemption_#{cv.public_id}",
            {
              status: "success",
              message: "Redeemed via Loyverse",
              redemption: Api::V2::Vouchers::VoucherRedemptionSerializer.new(result[:redemption]).serializable_hash
            }
          )

          # 2. Cleanup Loyverse discount outside the critical path.
          ::PosIntegrations::CleanupVoucherDiscountJob.perform_later(
            restaurant.id,
            cv.pos_metadata["loyverse_discount_id"]
          )
        end
      end
    end

    private

    def finalized_sale?(receipt_data)
      return false if receipt_data["cancelled_at"].present?

      status = receipt_data["status"]
      return status == "CLOSED" if status.present?

      Array(receipt_data["payments"]).any?
    end

    def discount_id_for(discount)
      return if discount.blank?

      discount["discount_id"] || discount["id"]
    end

    def discount_amount_for(discount)
      return 0.0 if discount.blank?

      (discount["amount"] || discount["money_amount"]).to_f
    end
  end
end
