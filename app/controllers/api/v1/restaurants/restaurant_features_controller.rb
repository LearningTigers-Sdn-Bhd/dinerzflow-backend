# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      class RestaurantFeaturesController < BaseController
        before_action :set_restaurant
        before_action :set_feature, only: [ :show, :update, :destroy ]

        # GET /api/v1/restaurants/:restaurant_id/features
        def index
          authorize @restaurant, :index?, policy_class: ::Restaurants::RestaurantFeaturePolicy

          features_by_name = @restaurant.restaurant_features.index_by(&:feature)
          data = RestaurantFeature.features.keys.map do |feature_name|
            feature = features_by_name[feature_name]
            feature_status_payload(feature_name, feature)
          end

          render_success(data: data)
        end

        # POST /api/v1/restaurants/:restaurant_id/features
        def create
          feature_name = create_feature_params[:feature]
          @feature = @restaurant.restaurant_features.find_or_initialize_by(feature: feature_name)

          authorize @feature, policy_class: ::Restaurants::RestaurantFeaturePolicy

          @feature.assign_attributes(config: create_feature_params[:config] || @feature.config, is_enabled: true)

          if @feature.save
            render_success(data: feature_payload(@feature), status: :created)
          else
            render_error(errors: @feature.errors.full_messages)
          end
        end

        # GET /api/v1/restaurants/:restaurant_id/features/:id
        # :id is the feature name (e.g., table_reservation)
        def show
          authorize(@feature || @restaurant, :show?, policy_class: ::Restaurants::RestaurantFeaturePolicy)
          render_success(data: feature_payload_for_show(params[:id], @feature))
        end

        # PATCH/PUT /api/v1/restaurants/:restaurant_id/features/:id
        def update
          authorize @feature, policy_class: ::Restaurants::RestaurantFeaturePolicy

          return render_feature_not_found unless @feature

          if @feature.update(feature_params)
            render_success(data: feature_payload(@feature))
          else
            render_error(errors: @feature.errors.full_messages)
          end
        end

        # DELETE /api/v1/restaurants/:restaurant_id/features/:id
        def destroy
          authorize(@feature || @restaurant, :destroy?, policy_class: ::Restaurants::RestaurantFeaturePolicy)
          return render_success(data: feature_payload_for_show(params[:id], nil), message: "Feature '#{params[:id]}' disabled successfully") unless @feature

          attrs = { is_enabled: false }
          attrs[:config] = {} if ActiveModel::Type::Boolean.new.cast(params[:wipe])

          if @feature.update(attrs)
            render_success(data: feature_payload(@feature), message: "Feature '#{params[:id]}' disabled successfully")
          else
            render_error(errors: @feature.errors.full_messages)
          end
        end

        private

        def set_feature
          @feature = @restaurant.restaurant_features.find_by(feature: params[:id])
        end

        def feature_params
          params.require(:feature).permit(config: {})
        end

        def create_feature_params
          params.require(:feature).permit(:feature, config: {})
        end

        def feature_payload(feature)
          {
            id: feature.id,
            feature: feature.feature,
            enabled: feature.is_enabled,
            config: feature.config,
            created_at: feature.created_at,
            updated_at: feature.updated_at
          }
        end

        def feature_payload_for_show(feature_name, feature)
          return feature_payload(feature) if feature.present?

          {
            feature: feature_name,
            enabled: false,
            config: nil
          }
        end

        def feature_status_payload(feature_name, feature)
          {
            feature: feature_name,
            enabled: feature&.is_enabled || false
          }
        end

        def render_feature_not_found
          render_error(message: "Feature '#{params[:id]}' not found for this restaurant", status: :not_found)
        end
      end
    end
  end
end
