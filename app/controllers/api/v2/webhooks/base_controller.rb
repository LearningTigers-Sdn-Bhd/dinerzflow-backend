# frozen_string_literal: true

module Api
  module V2
    module Webhooks
      class BaseController < Api::V2::BaseController
        auth_mode :api_key_only

        before_action :authorize_restaurant_access, if: :requires_restaurant_scope?

        private

        def requires_restaurant_scope?
          true
        end

        def restaurant_scope_identifier
          params[:restaurant_id]
        end

        def authorize_restaurant_access
          identifier = restaurant_scope_identifier

          if identifier.blank?
            return render_error(message: "restaurant_id parameter is required", status: :bad_request)
          end

          restaurant = Restaurant.find_by(public_id: identifier)
          return render_error(message: "Restaurant not found or you do not have access", status: :forbidden) unless restaurant

          authorize_restaurant_record!(restaurant)
        end

        def authorize_restaurant_record!(restaurant)
          @restaurant = if current_user.super_admin? || current_user.admin?
            restaurant
          else
            current_user.restaurants.find_by(id: restaurant.id)
          end

          render_error(message: "Restaurant not found or you do not have access", status: :forbidden) unless @restaurant
        end

        def ensure_table_reservation_enabled
          unless feature_enabled?(:table_reservation)
            render_error(message: "Table reservation feature is disabled for this restaurant.", status: :forbidden)
          end
        end

        def feature_enabled?(feature_name)
          @restaurant.restaurant_features.enabled.exists?(feature: feature_name)
        end
      end
    end
  end
end
