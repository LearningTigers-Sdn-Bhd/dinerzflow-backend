# frozen_string_literal: true

module Api
  module V2
    module Customers
      class LoyaltyPointsController < BaseController
        before_action :set_customer

        def index
          authorize @customer, policy_class: ::Restaurants::CustomerPolicy

          transactions = @customer.customer_loyalty_point_transactions.order(created_at: :desc, id: :desc)
          summary = @customer.customer_loyalty_point || CustomerLoyaltyPoint.new(customer: @customer)

          render_success(
            data: {
              summary: Api::V2::Customers::CustomerLoyaltyPointSerializer.new(summary).serializable_hash,
              transactions: Api::V2::Customers::CustomerLoyaltyPointTransactionSerializer.new(transactions).serializable_hash
            }
          )
        end
      end
    end
  end
end
