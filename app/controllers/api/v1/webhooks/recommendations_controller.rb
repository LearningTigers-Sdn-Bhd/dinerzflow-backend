# frozen_string_literal: true

module Api
  module V1
    module Webhooks
      class RecommendationsController < Api::V1::Webhooks::BaseController
        RECOMMENDATIONS_VIEWED_POINTS = 10

        # No Pundit authorization for webhooks — rely on API key and the restaurant identifier
        def index
          restaurant_id = params[:restaurant_id]

          if restaurant_id.blank?
            return render json: { success: false, message: "restaurant_id param is required" }, status: :unprocessable_content
          end

          @restaurant = find_restaurant(restaurant_id)
          prepare_customer_context
          recommendations = @restaurant.restaurant_recommendations.ordered

          render json: {
            success: true,
            data: recommendations.map { |r| recommendation_payload(r) }
          }, status: :ok
        rescue ActiveRecord::RecordNotFound
          render json: { success: false, message: "Restaurant not found" }, status: :not_found
        end

        private

        def prepare_customer_context
          return unless params[:phone].present?

          customer = @restaurant.customers.includes(:customer_loyalty_point).find_by(phone: params[:phone])
          return unless customer

          award_date = Time.use_zone(@restaurant.timezone) { Time.zone.today }

          Customers::LoyaltyPointsService.new(customer: customer).earn_points_once_per_day(
            points: RECOMMENDATIONS_VIEWED_POINTS,
            event: "recommendations_viewed",
            award_date: award_date,
            note: "Recommendations viewed",
            metadata: { "restaurant_id" => @restaurant.id }
          )
        end

        def find_restaurant(restaurant_identifier)
          if restaurant_identifier.to_s.match?(/\A\d+\z/)
            Restaurant.find(restaurant_identifier)
          else
            Restaurant.find_by!(public_id: restaurant_identifier)
          end
        end

        def recommendation_payload(recommendation)
          payload = {
            public_id: recommendation.public_id,
            name: recommendation.name,
            media_type: recommendation.media_type,
            message: recommendation.message,
            send_order: recommendation.send_order,
            created_at: recommendation.created_at,
            updated_at: recommendation.updated_at
          }

          if recommendation.image? && recommendation.image.attached?
            payload[:image_url] = url_for(recommendation.image)
          elsif recommendation.pdf? && recommendation.document.attached?
            payload[:document_url] = rails_blob_url(recommendation.document, host: request.base_url)
          end

          payload
        end
      end
    end
  end
end
