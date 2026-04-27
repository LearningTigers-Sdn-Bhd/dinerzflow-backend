# frozen_string_literal: true

module Api
  module V2
    module Tables
      class BaseController < Api::V2::BaseController
        include ShiftHelpers

        around_action :with_restaurant_time_zone

        private

        def current_restaurant
          return @current_restaurant if defined?(@current_restaurant)

          identifier = params[:restaurant_id] || params.dig(:reservation_setting, :restaurant_id) || params.dig(:section, :restaurant_id) || params.dig(:table, :restaurant_id) || params.dig(:reservation, :restaurant_id)
          @current_restaurant = identifier.present? ? Restaurant.find_by(public_id: identifier) : nil
        end

        def require_restaurant!
          @restaurant = current_restaurant
          return if @restaurant.present?

          render_error(message: "Restaurant not found", status: :not_found)
        end

        def reservation_config
          @reservation_config ||= @restaurant.enabled_restaurant_features.find_by(feature: :table_reservation)&.feature_config || Features::TableReservationConfig.new({})
        end

        def with_restaurant_time_zone
          restaurant = current_restaurant
          return yield unless restaurant&.timezone.present?

          Time.use_zone(restaurant.timezone) { yield }
        end
      end
    end
  end
end
