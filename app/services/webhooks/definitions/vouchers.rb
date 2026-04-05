# frozen_string_literal: true

module Webhooks
  module Definitions
    class Vouchers
      ENDPOINTS = [
        {
          slug: "vouchers-auto-distribute",
          name: "Auto Distribute Single Voucher",
          description: "Assigns a specific voucher to a customer.",
          category: "vouchers",
          selection_mode: "single",
          context_key: :active_vouchers,
          method: "POST",
          path: "/api/v1/webhooks/vouchers/auto_distribute",
          payload_example: {
            restaurant_public_id: "string",
            phone: "string",
            name: "string (optional)",
            email: "string (optional)",
            voucher_code: "string (either voucher_code or voucher_id is required)",
            voucher_id: "integer (optional)"
          },
          optional_fields: [ "name", "email", "voucher_id" ],
          response_scenarios: [
            {
              label: "Success",
              body: { success: true, customer_vouchers: [ { public_id: "cv_abc123", code: "KM8P92RQ" } ], message: "Voucher distributed" }
            },
            {
              label: "Error (Already Claimed)",
              body: { success: false, message: "Customer has already claimed this voucher" }
            },
            {
              label: "Unauthorized",
              body: { error: "Invalid or expired API key" }
            },
            {
              label: "Forbidden",
              body: { message: "You do not have access to this restaurant", success: false }
            }
          ]
        },
        {
          slug: "vouchers-auto-distribute-all",
          name: "Auto Distribute All Active Vouchers",
          description: "Assigns all currently active vouchers for the restaurant to a customer.",
          category: "vouchers",
          selection_mode: "reference",
          context_key: :active_vouchers,
          method: "POST",
          path: "/api/v1/webhooks/vouchers/auto_distribute_all",
          payload_example: {
            restaurant_public_id: "string",
            phone: "string",
            name: "string (optional)",
            email: "string (optional)"
          },
          optional_fields: [ "name", "email" ],
          response_scenarios: [
            {
              label: "Success",
              body: { success: true, customer_vouchers: [ { public_id: "cv_abc123", code: "KM8P92RQ" }, { public_id: "cv_def456", code: "XJ4L71TY" } ], message: "All vouchers distributed" }
            },
            {
              label: "Unauthorized",
              body: { error: "Invalid or expired API key" }
            },
            {
              label: "Forbidden",
              body: { message: "You do not have access to this restaurant", success: false }
            }
          ]
        },
        {
          slug: "vouchers-bulk-distribute",
          name: "Bulk Distribute Vouchers",
          description: "Assigns multiple specific vouchers to a customer at once.",
          category: "vouchers",
          selection_mode: "multi",
          context_key: :active_vouchers,
          method: "POST",
          path: "/api/v1/webhooks/vouchers/bulk_distribute",
          payload_example: {
            restaurant_public_id: "string",
            phone: "string",
            name: "string (optional)",
            email: "string (optional)",
            voucher_codes: [ "string" ],
            voucher_ids: [ "integer" ]
          },
          optional_fields: [ "name", "email", "voucher_ids" ],
          response_scenarios: [
            {
              label: "Success",
              body: { success: true, message: "Vouchers distributed successfully", customer_vouchers: [ { public_id: "cv_abc123", code: "KM8P92RQ" }, { public_id: "cv_def456", code: "XJ4L71TY" } ], customer_phone: "+1234567890" }
            },
            {
              label: "Unauthorized",
              body: { error: "Invalid or expired API key" }
            },
            {
              label: "Forbidden",
              body: { message: "You do not have access to this restaurant", success: false }
            }
          ]
        },
        {
          slug: "vouchers-fetch-customer-vouchers",
          name: "Fetch Customer Vouchers",
          description: "Retrieves all redeemable vouchers currently held by a customer.",
          category: "vouchers",
          selection_mode: "none",
          method: "POST",
          path: "/api/v1/webhooks/vouchers/fetch_customer_vouchers",
          payload_example: {
            restaurant_public_id: "string",
            phone: "string (either phone, public_id, or id is required)",
            public_id: "string (alternative to phone)",
            id: "integer (alternative to phone)"
          },
          response_scenarios: [
            {
              label: "Success",
              body: { success: true, message: "Fetched 2 redeemable vouchers", customer_vouchers: [ { public_id: "cv_abc123", code: "KM8P92RQ" }, { public_id: "cv_def456", code: "XJ4L71TY" } ] }
            },
            {
              label: "Unauthorized",
              body: { error: "Invalid or expired API key" }
            },
            {
              label: "Forbidden",
              body: { message: "You do not have access to this restaurant", success: false }
            }
          ]
        },
        {
          slug: "vouchers-claim-batch",
          name: "Claim Voucher Batch",
          description: "Retrieves customer vouchers (public IDs and codes) from a batch ID and phone number (Solution 1 for WhatsApp).",
          category: "vouchers",
          selection_mode: "none",
          method: "POST",
          path: "/api/v1/webhooks/vouchers/claim_batch",
          payload_example: {
            batch_id: "BCH_XYZ123",
            phone: "string"
          },
          response_scenarios: [
            {
              label: "Success",
              body: {
                success: true,
                phone: "+60123456789",
                customer_vouchers: [ { public_id: "cv_abc123", code: "KM8P92RQ" }, { public_id: "cv_def456", code: "XJ4L71TY" } ],
                event_message: "festives"
              }
            },
            {
              label: "Not Found",
              body: { success: false, message: "Invalid batch ID or phone number." }
            },
            {
              label: "Forbidden",
              body: { success: false, message: "You are not authorized to claim this voucher batch." }
            },
            {
              label: "Unauthorized",
              body: { error: "Invalid or expired API key" }
            }
          ]
        }
      ].freeze
    end
  end
end
