# frozen_string_literal: true

module Api
  module V2
    module RestaurantScoped
      extend ActiveSupport::Concern

      included do
        around_action :with_restaurant_time_zone
      end

      private

      def set_restaurant
        @restaurant = current_restaurant
        return if @restaurant.present?

        render_error(message: "Restaurant not found", status: :not_found)
      end

      def current_restaurant
        return @current_restaurant if defined?(@current_restaurant)

        identifier = restaurant_scope_identifier
        @current_restaurant = if identifier.blank?
          nil
        else
          # V2: Resolve restaurant_id using public_id only
          Restaurant.find_by(public_id: identifier)
        end
      end

      def restaurant_scope_identifier
        params[:restaurant_id]
      end

      def with_restaurant_time_zone
        restaurant = current_restaurant
        return yield unless restaurant&.timezone.present?

        Time.use_zone(restaurant.timezone) { yield }
      end
    end
  end
end
