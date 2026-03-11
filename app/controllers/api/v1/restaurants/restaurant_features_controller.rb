# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      class RestaurantFeaturesController < BaseController
        before_action :set_restaurant
        before_action :set_feature, only: [:show, :update, :destroy]

        # GET /api/v1/restaurants/:restaurant_id/features
        def index
          authorize @restaurant, :index?, policy_class: ::Restaurants::RestaurantFeaturePolicy
          features = @restaurant.restaurant_features
          render_success(data: features.map { |f| feature_payload(f) })
        end

        # GET /api/v1/restaurants/:restaurant_id/features/:id
        # :id is the feature name (e.g., table_reservation)
        def show
          authorize @feature, policy_class: ::Restaurants::RestaurantFeaturePolicy
          render_success(data: feature_payload(@feature))
        end

        # PATCH/PUT /api/v1/restaurants/:restaurant_id/features/:id
        def update
          # If feature doesn't exist, we'll create it (Upsert pattern)
          @feature ||= @restaurant.restaurant_features.new(feature: params[:id])
          
          authorize @feature, policy_class: ::Restaurants::RestaurantFeaturePolicy
          
          if @feature.update(feature_params)
            render_success(data: feature_payload(@feature))
          else
            render_error(errors: @feature.errors.full_messages)
          end
        end

        # DELETE /api/v1/restaurants/:restaurant_id/features/:id
        def destroy
          authorize @feature, policy_class: ::Restaurants::RestaurantFeaturePolicy
          @feature.destroy!
          render_success(message: "Feature '#{params[:id]}' disabled successfully")
        end

        private

        def set_restaurant
          @restaurant = Restaurant.find_by(public_id: params[:restaurant_id]) ||
                        Restaurant.find_by(slug: params[:restaurant_id]) ||
                        Restaurant.find_by(id: params[:restaurant_id])
          render_error(message: "Restaurant not found", status: :not_found) unless @restaurant
        end

        def set_feature
          @feature = @restaurant.restaurant_features.find_by(feature: params[:id])
          # If update, we might not have a feature yet, so we don't 404 here
          return if action_name == 'update'
          
          render_error(message: "Feature '#{params[:id]}' not found for this restaurant", status: :not_found) unless @feature
        end

        def feature_params
          params.require(:feature).permit(config: {})
        end

        def feature_payload(feature)
          {
            id: feature.id,
            feature: feature.feature,
            config: feature.config,
            created_at: feature.created_at,
            updated_at: feature.updated_at
          }
        end
      end
    end
  end
end
