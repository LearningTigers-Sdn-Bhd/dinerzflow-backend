# frozen_string_literal: true

module Api
  module V2
    module Restaurants
      class FeaturesController < Api::V2::Restaurants::BaseController
        before_action :set_feature, only: [ :show, :update, :destroy ]

        def index
          authorize @restaurant, :index?, policy_class: ::Restaurants::RestaurantFeaturePolicy

          features_by_name = @restaurant.restaurant_features.index_by(&:feature)
          data = RestaurantFeature.features.keys.map do |feature_name|
            feature = features_by_name[feature_name]
            feature ? serialize_feature(feature) : disabled_feature_payload(feature_name)
          end

          render_success(data: data)
        end

        def show
          authorize(@feature || @restaurant, :show?, policy_class: ::Restaurants::RestaurantFeaturePolicy)
          render_success(data: @feature ? serialize_feature(@feature) : disabled_feature_payload(params[:feature]))
        end

        def update
          feature = @feature || @restaurant.restaurant_features.find_or_initialize_by(feature: params[:feature])
          authorize feature, @feature.present? ? :update? : :create?, policy_class: ::Restaurants::RestaurantFeaturePolicy

          feature.assign_attributes(config: feature_params[:config] || feature.config, is_enabled: true)

          if feature.save
            render_success(data: serialize_feature(feature))
          else
            render_error(errors: feature.errors)
          end
        end

        def destroy
          authorize(@feature || @restaurant, :destroy?, policy_class: ::Restaurants::RestaurantFeaturePolicy)

          unless @feature
            return render_success(data: disabled_feature_payload(params[:feature]))
          end

          attrs = { is_enabled: false }
          attrs[:config] = {} if ActiveModel::Type::Boolean.new.cast(params[:wipe])

          if @feature.update(attrs)
            render_success(data: serialize_feature(@feature))
          else
            render_error(errors: @feature.errors)
          end
        end

        private

        def set_feature
          @feature = @restaurant.restaurant_features.find_by(feature: params[:feature])
        end

        def feature_params
          raw_params = params[:feature].is_a?(ActionController::Parameters) ? params[:feature] : params
          raw_params.permit(config: {})
        end

        def disabled_feature_payload(feature_name)
          {
            feature: feature_name,
            enabled: false,
            config: nil
          }
        end

        def serialize_feature(feature)
          Api::V2::Restaurants::RestaurantFeatureSerializer.new(feature).serializable_hash
        end

        def restaurant_scope_identifier
          params[:restaurant_id]
        end
      end
    end
  end
end
