# frozen_string_literal: true

module Api
  module V2
    module Customers
      class ReviewsController < BaseController
        before_action :set_customer
        before_action :set_review, only: [ :show ]

        def index
          authorize @customer, policy_class: ::Restaurants::CustomerPolicy
          reviews = @customer.customer_reviews.order(completed_at: :desc, created_at: :desc, id: :desc)
          render_success(data: Api::V2::Customers::CustomerReviewSerializer.new(reviews).serializable_hash)
        end

        def show
          authorize @customer, policy_class: ::Restaurants::CustomerPolicy
          render_success(data: Api::V2::Customers::CustomerReviewSerializer.new(@review).serializable_hash)
        end

        private

        def set_review
          @review = @customer.customer_reviews.find_by(id: params[:review_id])
          return if @review.present?

          render_error(message: "Customer review not found", status: :not_found)
        end
      end
    end
  end
end
