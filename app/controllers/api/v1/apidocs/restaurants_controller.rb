# frozen_string_literal: true

module Api
  module V1
    module Apidocs
      class RestaurantsController < Api::V1::Apidocs::BaseController
        # BaseController already handles:
        # 1. skip_before_action :authenticate_request!
        # 2. set_restaurant (by :restaurant_id)
        # 3. ensure_api_docs_exposed!

        def show
          # Use a public-safe payload (similar to the private one, but without sensitive fields)
          render_success(data: restaurant_payload(@restaurant))
        end

        private

        def restaurant_payload(restaurant)
          {
            id: restaurant.id,
            public_id: restaurant.public_id,
            name: restaurant.name,
            slug: restaurant.slug,
            features: restaurant.enabled_restaurant_features.map { |rf| { feature: rf.feature } }
          }
        end
      end
    end
  end
end
