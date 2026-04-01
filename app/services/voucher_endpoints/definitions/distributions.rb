# frozen_string_literal: true

module VoucherEndpoints
  module Definitions
    class Distributions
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
        description: "The unique identifier of the voucher"
      }.freeze

      ENDPOINTS = [
        {
          slug: "vouchers-distribute",
          name: "Distribute Vouchers to Selected Customers",
          description: "Distributes one or more specific vouchers to a selected list of customers by their public_ids.",
          category: "distributions",
          method: "POST",
          path: "/api/v1/restaurants/:restaurant_id/vouchers/distribute",
          path_params: [ RESTAURANT_ID_PARAM ],
          payload_example: {
            voucher_ids: [ "vouch_abc123", "vouch_def456" ],
            customer_ids: [ "cust_111", "cust_222" ]
          },
          response_scenarios: [
            {
              label: "Success",
              body: {
                success: true,
                message: "Vouchers distributed successfully",
                distributed: 4,
                skipped: 0
              }
            },
            {
              label: "Missing Params",
              body: { success: false, message: "voucher_ids and customer_ids are required." }
            },
            {
              label: "Forbidden",
              body: { success: false, message: "You are not authorized to perform this action." }
            }
          ]
        },
        {
          slug: "vouchers-distribute-to-all",
          name: "Distribute Voucher to All Customers",
          description: "Distributes a single voucher to all customers registered under the restaurant.",
          category: "distributions",
          method: "POST",
          path: "/api/v1/restaurants/:restaurant_id/vouchers/:id/distribute_to_all",
          path_params: [ RESTAURANT_ID_PARAM, ID_PARAM ],
          payload_example: nil,
          response_scenarios: [
            {
              label: "Success",
              body: {
                success: true,
                message: "Voucher distributed to all customers",
                distributed: 50,
                skipped: 3
              }
            },
            {
              label: "Not Found",
              body: { success: false, message: "Voucher not found" }
            },
            {
              label: "Forbidden",
              body: { success: false, message: "You are not authorized to perform this action." }
            }
          ]
        },
        {
          slug: "vouchers-distribute-all-to-all",
          name: "Distribute All Vouchers to All Customers",
          description: "Distributes all active vouchers for the restaurant to every registered customer in a single bulk operation.",
          category: "distributions",
          method: "POST",
          path: "/api/v1/restaurants/:restaurant_id/vouchers/distribute_all_to_all",
          path_params: [ RESTAURANT_ID_PARAM ],
          payload_example: nil,
          response_scenarios: [
            {
              label: "Success",
              body: {
                success: true,
                message: "All vouchers distributed to all customers",
                distributed: 200,
                skipped: 10
              }
            },
            {
              label: "Forbidden",
              body: { success: false, message: "You are not authorized to perform this action." }
            }
          ]
        }
      ].freeze
    end
  end
end
