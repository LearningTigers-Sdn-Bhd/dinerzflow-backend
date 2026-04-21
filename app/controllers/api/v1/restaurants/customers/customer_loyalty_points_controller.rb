# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Customers
        class CustomerLoyaltyPointsController < BaseController
          before_action :set_restaurant
          before_action :set_customer

          def index
            authorize Customer, policy_class: ::Restaurants::CustomerPolicy

            render_success(
              data: {
                summary: loyalty_points_summary_payload,
                transactions: loyalty_point_transactions_scope.map { |transaction| loyalty_point_transaction_payload(transaction) }
              }
            )
          end

          private

          def set_customer
            @customer = @restaurant.customers.find_by(public_id: params[:customer_id]) ||
                        @restaurant.customers.find_by(id: params[:customer_id])

            render_error(message: "Customer not found", status: :not_found) unless @customer
          end

          def loyalty_points_summary_payload
            summary = @customer.customer_loyalty_point

            {
              current_points: summary&.current_points || 0,
              lifetime_earned_points: summary&.lifetime_earned_points || 0,
              lifetime_redeemed_points: summary&.lifetime_redeemed_points || 0,
              lifetime_expired_points: summary&.lifetime_expired_points || 0
            }
          end

          def loyalty_point_transactions_scope
            @customer.customer_loyalty_point_transactions.order(created_at: :desc, id: :desc)
          end

          def loyalty_point_transaction_payload(transaction)
            {
              id: transaction.id,
              reference_id: transaction.reference_id,
              transaction_type: transaction.transaction_type,
              points: transaction.points,
              note: transaction.note,
              metadata: transaction.metadata,
              created_at: transaction.created_at
            }
          end
        end
      end
    end
  end
end
