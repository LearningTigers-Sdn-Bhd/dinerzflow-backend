# frozen_string_literal: true

module PosIntegrations
  module Webhooks
    class BaseStrategy
      attr_reader :restaurant, :request, :params

      def initialize(restaurant, request)
        @restaurant = restaurant
        @request = request
        @params = request.params
      end

      def verify_signature!
        raise NotImplementedError, "#{self.class} must implement verify_signature!"
      end

      def normalize_events
        raise NotImplementedError, "#{self.class} must implement normalize_events"
      end

      private

      def config
        @config ||= restaurant.restaurant_features.find_by(feature: :pos_system_integration)&.config || {}
      end
    end
  end
end
