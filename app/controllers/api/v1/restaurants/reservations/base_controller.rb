# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Reservations
        # Shared base for all reservation-scoped controllers.
        # Provides the :set_restaurant before_action and the @restaurant ivar
        # so individual controllers don't have to repeat the look-up.
        class BaseController < Api::V1::BaseController
          before_action :set_restaurant

          private

          def set_restaurant
            @restaurant = Restaurant.find_by(public_id: params[:restaurant_id]) ||
                          Restaurant.find_by(id: params[:restaurant_id])

            render_error(message: "Restaurant not found", status: :not_found) unless @restaurant
          end
        end
      end
    end
  end
end
