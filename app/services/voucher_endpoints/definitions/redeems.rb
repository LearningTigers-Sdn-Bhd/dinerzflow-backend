# frozen_string_literal: true

module VoucherEndpoints
  module Definitions
    class Redeems
      ENDPOINTS = [
        {
          slug: "vouchers-redeems-create",
          name: "Redeem Voucher",
          description: "Redeems a customer voucher by its public_id. Records the transaction with original, discounted, and final price amounts.",
          category: "redeems",
          method: "POST",
          path: "/api/v1/restaurants/:restaurant_id/vouchers/redeems",
          payload_example: {
            public_id: "string (customer voucher public_id)",
            original_price: "decimal",
            discounted_price: "decimal",
            final_price: "decimal"
          },
          response_scenarios: [
            {
              label: "Success",
              body: { success: true, message: "Voucher redeemed successfully" }
            },
            {
              label: "Already Redeemed",
              body: { success: false, message: "Voucher has already been redeemed" }
            },
            {
              label: "Not Found",
              body: { success: false, message: "Customer voucher not found" }
            },
            {
              label: "Forbidden",
              body: { success: false, message: "You are not authorized to perform this action." }
            }
          ]
        },
        {
          slug: "vouchers-redeems-verify",
          name: "Verify Customer Voucher",
          description: "Verifies whether a customer voucher is valid and eligible for redemption by its public_id.",
          category: "redeems",
          method: "GET",
          path: "/api/v1/restaurants/:restaurant_id/vouchers/redeems/:id/verify",
          payload_example: nil,
          response_scenarios: [
            {
              label: "Valid",
              body: {
                success: true,
                valid: true,
                message: "Voucher is valid",
                voucher: {
                  code: "WELCOME10",
                  name: "Welcome Voucher",
                  voucher_type: "percentage",
                  value: "10.0"
                }
              }
            },
            {
              label: "Invalid (Expired)",
              body: { success: false, valid: false, message: "Voucher has expired" }
            },
            {
              label: "Invalid (Already Redeemed)",
              body: { success: false, valid: false, message: "Voucher has already been redeemed" }
            },
            {
              label: "Not Found",
              body: { success: false, message: "Customer voucher not found" }
            }
          ]
        }
      ].freeze
    end
  end
end
