# frozen_string_literal: true

module Api
  module V1
    module Apidocs
      class BaseController < Api::V1::BaseController
        skip_before_action :authenticate_request!
        before_action :set_restaurant
        before_action :ensure_api_docs_exposed!

        private

        def set_restaurant
          @restaurant = Restaurant.kept.find_by!(public_id: params[:restaurant_id])
        rescue ActiveRecord::RecordNotFound
          render_error(errors: [ "Restaurant not found" ], status: :not_found)
        end

        def ensure_api_docs_exposed!
          feature = @restaurant.restaurant_features.find_by(feature: "expose_api_docs")
          return if feature.present?

          render_error(errors: [ "API documentation is not exposed for this restaurant" ], status: :forbidden)
        end
      end
    end
  end
end
