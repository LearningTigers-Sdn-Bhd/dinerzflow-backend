# frozen_string_literal: true

module Api
  module V2
    module Webhooks
      class RecommendationsController < BaseController
        def index
          prepare_customer_context
          recommendations = @restaurant.restaurant_recommendations.ordered

          render_success(data: recommendations.map { |recommendation| recommendation_payload(recommendation) })
        end

        private

        def prepare_customer_context
          phone = params[:phone].to_s.strip
          return if phone.blank?

          customer = @restaurant.customers.includes(:customer_loyalty_point).find_by(phone: phone)
          return unless customer

          ::Customers::LoyaltyPointsService.new(customer: customer).trigger_action(
            :recommendations_viewed,
            note: "Recommendations viewed",
            metadata: { "restaurant_id" => @restaurant.id }
          )
        end

        def recommendation_payload(recommendation)
          payload = {
            id: recommendation.public_id,
            name: recommendation.name,
            media_type: recommendation.media_type,
            message: recommendation.message,
            send_order: recommendation.send_order,
            created_at: recommendation.created_at&.iso8601,
            updated_at: recommendation.updated_at&.iso8601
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
