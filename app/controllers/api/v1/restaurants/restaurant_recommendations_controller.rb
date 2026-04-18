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
          @recommendation = @restaurant.restaurant_recommendations.new(processed_recommendation_params)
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

          # Handle image purging if explicit empty string is sent
          if params.dig(:recommendation, :image) == ""
            @recommendation.image.purge
          end

          if @recommendation.update(processed_recommendation_params)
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

        def reorder
          authorize @restaurant.restaurant_recommendations.new, policy_class: ::Restaurants::RestaurantRecommendationPolicy

          ordered_public_ids = reorder_ordered_public_ids
          return unless ordered_public_ids

          reordered = nil

          RestaurantRecommendation.transaction do
            recommendations = @restaurant
              .restaurant_recommendations
              .lock
              .to_a

            current_public_ids = recommendations.map(&:public_id)
            unless current_public_ids.sort == ordered_public_ids.sort
              render_error(
                errors: [ "ordered_public_ids must contain all and only this restaurant recommendations" ],
                status: :unprocessable_content
              )
              raise ActiveRecord::Rollback
            end

            records_by_public_id = recommendations.index_by(&:public_id)
            temporary_offset = recommendations.length

            recommendations.each do |recommendation|
              recommendation.update_columns(send_order: recommendation.send_order + temporary_offset)
            end

            ordered_public_ids.each_with_index do |public_id, index|
              records_by_public_id.fetch(public_id).update_columns(send_order: index + 1)
            end

            reordered = @restaurant.restaurant_recommendations.ordered
          end

          return if performed?

          render_success(data: reordered.map { |recommendation| recommendation_payload(recommendation) })
        end

        private

        def set_recommendation
          @recommendation = @restaurant.restaurant_recommendations.find_by!(public_id: params[:id])
        end

        def recommendation_params
          params.require(:recommendation).permit(:name, :media_type, :message, :image)
        end

        def processed_recommendation_params
          p = recommendation_params
          if params.dig(:recommendation, :image).is_a?(ActionDispatch::Http::UploadedFile)
            p
          else
            p.except(:image)
          end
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
            send_order: recommendation.send_order,
            created_at: recommendation.created_at,
            updated_at: recommendation.updated_at
          }

          if recommendation.image? && recommendation.image.attached?
            payload[:image_url] = Rails.application.routes.url_helpers.url_for(recommendation.image)
          elsif recommendation.pdf? && recommendation.document.attached?
            payload[:document_url] = Rails.application.routes.url_helpers.rails_blob_url(
              recommendation.document,
              host: request.base_url
            )
          end

          payload
        end

        def reorder_ordered_public_ids
          ordered_public_ids = params[:ordered_public_ids]

          unless ordered_public_ids.is_a?(Array) && ordered_public_ids.all? { |value| value.is_a?(String) && value.present? }
            render_error(
              errors: [ "ordered_public_ids must be a non-empty array of recommendation public IDs" ],
              status: :unprocessable_content
            )
            return nil
          end

          if ordered_public_ids.empty?
            render_error(
              errors: [ "ordered_public_ids cannot be empty" ],
              status: :unprocessable_content
            )
            return nil
          end

          if ordered_public_ids.uniq.length != ordered_public_ids.length
            render_error(
              errors: [ "ordered_public_ids cannot contain duplicates" ],
              status: :unprocessable_content
            )
            return nil
          end

          ordered_public_ids
        end
      end
    end
  end
end
