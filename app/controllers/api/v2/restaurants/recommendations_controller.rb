# frozen_string_literal: true

module Api
  module V2
    module Restaurants
      class RecommendationsController < BaseController
        before_action :set_restaurant
        before_action :set_recommendation, only: [ :show, :update, :destroy ]

        def index
          authorize RestaurantRecommendation, policy_class: ::Restaurants::RestaurantRecommendationPolicy

          scope = policy_scope(@restaurant.restaurant_recommendations, policy_scope_class: ::Restaurants::RestaurantRecommendationPolicy::Scope)

          # No pagination for non-generic features (consistent with V1)
          render_success(data: Api::V2::RecommendationSerializer.new(scope.ordered).serializable_hash)
        end

        def show
          authorize @recommendation, policy_class: ::Restaurants::RestaurantRecommendationPolicy
          render_success(data: Api::V2::RecommendationSerializer.new(@recommendation).serializable_hash)
        end

        def create
          @recommendation = @restaurant.restaurant_recommendations.new(processed_recommendation_params)
          authorize @recommendation, policy_class: ::Restaurants::RestaurantRecommendationPolicy

          if @recommendation.save
            attach_document if recommendation_document.present?

            render_success(data: Api::V2::RecommendationSerializer.new(@recommendation).serializable_hash, status: :created)
          else
            render_error(errors: @recommendation.errors)
          end
        end

        def update
          authorize @recommendation, policy_class: ::Restaurants::RestaurantRecommendationPolicy

          if recommendation_image == ""
            @recommendation.image.purge
          end

          if @recommendation.update(processed_recommendation_params)
            attach_document if recommendation_document.present?

            render_success(data: Api::V2::RecommendationSerializer.new(@recommendation).serializable_hash)
          else
            render_error(errors: @recommendation.errors)
          end
        end

        def destroy
          authorize @recommendation, policy_class: ::Restaurants::RestaurantRecommendationPolicy
          @recommendation.destroy!
          render_success(data: { id: params[:id], purged: true })
        end

        def update_order
          authorize @restaurant.restaurant_recommendations.new, :reorder?, policy_class: ::Restaurants::RestaurantRecommendationPolicy

          ordered_public_ids = reorder_ordered_public_ids
          return unless ordered_public_ids

          reordered = nil

          RestaurantRecommendation.transaction do
            recommendations = @restaurant.restaurant_recommendations.lock.to_a

            current_public_ids = recommendations.map(&:public_id)
            unless current_public_ids.sort == ordered_public_ids.sort
              render_error(
                errors: [ { code: "invalid", message: "ordered_public_ids must contain all and only this restaurant recommendations" } ],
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

          render_success(data: Api::V2::RecommendationSerializer.new(reordered).serializable_hash)
        end

        private

        def set_recommendation
          @recommendation = @restaurant.restaurant_recommendations.find_by!(public_id: params[:id])
        end

        def recommendation_params
          p = params.key?(:recommendation) ? params.require(:recommendation) : params
          p.permit(:name, :media_type, :message, :image)
        end

        def processed_recommendation_params
          p = recommendation_params
          if recommendation_image.is_a?(ActionDispatch::Http::UploadedFile)
            p
          else
            p.except(:image)
          end
        end

        def recommendation_image
          params.key?(:recommendation) ? params.dig(:recommendation, :image) : params[:image]
        end

        def recommendation_document
          params.key?(:recommendation) ? params.dig(:recommendation, :document) : params[:document]
        end

        def attach_document
          @recommendation.document.attach(recommendation_document)
        end

        def reorder_ordered_public_ids
          ordered_public_ids = params[:ordered_public_ids]

          unless ordered_public_ids.is_a?(Array) && ordered_public_ids.all? { |value| value.is_a?(String) && value.present? }
            render_error(
              errors: [ { code: "invalid", message: "ordered_public_ids must be a non-empty array of recommendation public IDs" } ],
              status: :unprocessable_content
            )
            return nil
          end

          if ordered_public_ids.empty?
            render_error(
              errors: [ { code: "invalid", message: "ordered_public_ids cannot be empty" } ],
              status: :unprocessable_content
            )
            return nil
          end

          if ordered_public_ids.uniq.length != ordered_public_ids.length
            render_error(
              errors: [ { code: "invalid", message: "ordered_public_ids cannot contain duplicates" } ],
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
