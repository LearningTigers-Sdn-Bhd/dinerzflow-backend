# frozen_string_literal: true

module Api
  module V2
    module PosIntegrations
      class BaseController < Api::V2::BaseController
        include Api::V2::RestaurantScoped

        before_action :set_restaurant
        before_action :set_pos_feature

        private

        def set_pos_feature
          @pos_feature = @restaurant.restaurant_features.find_by(feature: :pos_system_integration)

          return if @pos_feature.present?

          render_error(
            message: "POS integration feature is not enabled for this restaurant.",
            status: :forbidden
          )
        end
      end
    end
  end
end
