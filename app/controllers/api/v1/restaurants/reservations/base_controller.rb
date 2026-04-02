# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Reservations
        # Shared base for all reservation-scoped controllers.
        # Provides the :set_restaurant before_action and the @restaurant ivar
        # so individual controllers don't have to repeat the look-up.
        class BaseController < ::Api::V1::Restaurants::BaseController
          before_action :set_restaurant
        end
      end
    end
  end
end
