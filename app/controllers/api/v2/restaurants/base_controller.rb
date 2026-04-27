# frozen_string_literal: true

module Api
  module V2
    module Restaurants
      class BaseController < Api::V2::BaseController
        include Api::V2::RestaurantScoped

        before_action :set_restaurant
      end
    end
  end
end
