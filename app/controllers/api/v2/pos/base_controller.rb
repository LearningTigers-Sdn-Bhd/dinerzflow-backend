# frozen_string_literal: true

module Api
  module V2
    module Pos
      class BaseController < Api::V2::BaseController
        include Api::V2::RestaurantScoped

        before_action :set_restaurant
        before_action :authorize_operator!
        before_action :require_pos_enabled!

        rescue_from ::Pos::Error do |exception|
          render_error(message: exception.message)
        end

        private

        def authorize_operator!
          authorize @restaurant, :operate?, policy_class: ::Restaurants::PosPolicy
        end

        def authorize_manager!
          authorize @restaurant, :manage?, policy_class: ::Restaurants::PosPolicy
        end

        def manager?
          ::Restaurants::PosPolicy.new(current_user, @restaurant).manage?
        end

        def require_pos_enabled!
          return if @restaurant.enabled_restaurant_features.exists?(feature: :native_pos)

          render_error(message: "POS is not enabled for this restaurant", status: :forbidden)
        end
      end
    end
  end
end
