# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      class RestaurantRecommendationsController < BaseController
        auth_mode :jwt_or_api_key
        before_action :set_restaurant
        before_action :set_recommendation, only: [ :show, :update, :destroy ]

        def index
          authorize RestaurantRecommendation, policy_class: ::Restaurants::RestaurantRecommendationPolicy

          scope = policy_scope(@restaurant.restaurant_recommendations, policy_scope_class: ::Restaurants::RestaurantRecommendationPolicy::Scope)

          # No pagination for non-generic features
          render_success(data: scope.ordered.map { |r| recommendation_payload(r) })
        end

        def show
          authorize @recommendation, policy_class: ::Restaurants::RestaurantRecommendationPolicy
          render_success(data: recommendation_payload(@recommendation))
        end

        def create
          @recommendation = @restaurant.restaurant_recommendations.new(recommendation_params)
          authorize @recommendation, policy_class: ::Restaurants::RestaurantRecommendationPolicy

          if @recommendation.save
            # Handle PDF attachment if provided
            attach_document if params[:recommendation][:document].present?

            render_success(data: recommendation_payload(@recommendation), status: :created)
          else
            render_error(errors: @recommendation.errors.full_messages)
          end
        end

        def update
          authorize @recommendation, policy_class: ::Restaurants::RestaurantRecommendationPolicy

          if @recommendation.update(recommendation_params)
            attach_document if params[:recommendation][:document].present?

            render_success(data: recommendation_payload(@recommendation))
          else
            render_error(errors: @recommendation.errors.full_messages)
          end
        end

        def destroy
          authorize @recommendation, policy_class: ::Restaurants::RestaurantRecommendationPolicy
          @recommendation.destroy!
          render_success(message: "Recommendation deleted successfully")
        end

        private

        def set_recommendation
          @recommendation = @restaurant.restaurant_recommendations.find_by!(public_id: params[:id])
        end

        def recommendation_params
          params.require(:recommendation).permit(:name, :media_type, :message, :image_token)
        end

        def attach_document
          @recommendation.document.attach(params[:recommendation][:document])
        end

        def recommendation_payload(recommendation)
          payload = {
            public_id: recommendation.public_id,
            name: recommendation.name,
            media_type: recommendation.media_type,
            message: recommendation.message,
            created_at: recommendation.created_at,
            updated_at: recommendation.updated_at
          }

          if recommendation.image?
            payload[:image_url] = recommendation.image&.image_token
          elsif recommendation.pdf? && recommendation.document.attached?
            payload[:document_url] = Rails.application.routes.url_helpers.rails_blob_url(
              recommendation.document,
              host: request.base_url
            )
          end

          payload
        end
      end
    end
  end
end
