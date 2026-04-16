# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Customers
        class CustomerReviewsController < BaseController
          before_action :set_restaurant
          before_action :set_customer
          before_action :set_customer_review, only: [ :show ]

          def index
            authorize Customer, policy_class: ::Restaurants::CustomerPolicy

            reviews = @customer.customer_reviews.order(completed_at: :desc, created_at: :desc, id: :desc)

            render_success(data: reviews.map { |review| customer_review_payload(review) })
          end

          def show
            authorize Customer, policy_class: ::Restaurants::CustomerPolicy

            render_success(data: customer_review_payload(@customer_review))
          end

          private

          def set_customer
            @customer = @restaurant.customers.find_by(public_id: params[:customer_id]) ||
                        @restaurant.customers.find_by(id: params[:customer_id])

            render_error(message: "Customer not found", status: :not_found) unless @customer
          end

          def set_customer_review
            @customer_review = @customer.customer_reviews.find_by(id: params[:id])
            return if @customer_review

            render_error(message: "Customer review not found", status: :not_found)
          end

          def customer_review_payload(customer_review)
            {
              id: customer_review.id,
              message: customer_review.message,
              proof_img_url: customer_review.proof_img_url,
              completed_at: customer_review.completed_at,
              star: customer_review.star,
              created_at: customer_review.created_at,
              updated_at: customer_review.updated_at
            }
          end
        end
      end
    end
  end
end
