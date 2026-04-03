# frozen_string_literal: true

module VoucherEndpoints
  module Definitions
    class Redeems
      RESTAURANT_ID_PARAM = {
        name: "restaurant_id",
        type: "string",
        required: true,
        description: "The unique identifier of the restaurant"
      }.freeze

      ID_PARAM = {
        name: "id",
        type: "string",
        required: true,
        description: "The unique identifier (UUID or short code) of the customer voucher"
      }.freeze

      ENDPOINTS = [
        {
          slug: "vouchers-redeems-create",
          name: "Redeem Voucher",
          description: "Redeems a customer voucher by its identifier (UUID or short code). Records the transaction with original, discounted, and final price amounts.",
          category: "redeems",
          method: "POST",
          path: "/api/v1/restaurants/:restaurant_id/vouchers/redeems",
          path_params: [ RESTAURANT_ID_PARAM ],
          payload_example: {
            identifier: "string (customer voucher public_id or 8-char short code)",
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
          description: "Verifies whether a customer voucher is valid and eligible for redemption by its identifier (UUID or short code).",
          category: "redeems",
          method: "GET",
          path: "/api/v1/restaurants/:restaurant_id/vouchers/redeems/:id/verify",
          path_params: [ RESTAURANT_ID_PARAM, ID_PARAM ],
          payload_example: nil,
          response_scenarios: [
            {
              label: "Valid",
              body: {
                success: true,
                valid: true,
                message: "Voucher is valid",
                data: {
                  public_id: "cv_123",
                  code: "C98SPII9",
                  customer: {
                    name: "John Doe",
                    email: "john@example.com",
                    phone: "+123456789"
                  },
                  voucher: {
                    name: "Welcome Voucher",
                    code: "WELCOME10",
                    voucher_type: "percentage",
                    value: "10.0",
                    description: "10% off for new customers"
                  },
                  available_redemptions: 1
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
