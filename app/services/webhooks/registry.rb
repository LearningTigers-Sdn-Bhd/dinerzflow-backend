# frozen_string_literal: true

module Webhooks
  class Registry
    # Define the mapping of definition modules to their required features
    # nil means always available
    FEATURE_MAPPING = {
      ::Webhooks::Definitions::Onboarding => nil,
      ::Webhooks::Definitions::Recommendations => nil,
      ::Webhooks::Definitions::Vouchers => nil,
      ::Webhooks::Definitions::Reservations => "table_reservation"
    }.freeze

    def self.all(restaurant: nil, base_url: nil)
      endpoints(restaurant: restaurant).map { |ep| with_full_url(ep, base_url) }
    end

    def self.find_by_slug(slug, restaurant: nil, base_url: nil)
      endpoint = endpoints(restaurant: restaurant).find { |ep| ep[:slug] == slug }
      return nil unless endpoint

      with_full_url(endpoint, base_url)
    end

    def self.endpoints(restaurant: nil)
      enabled_features = restaurant&.enabled_restaurant_features&.pluck(:feature) || []

      active_definitions(enabled_features).flat_map { |mod| mod::ENDPOINTS }
    end

    def self.active_definitions(enabled_features)
      FEATURE_MAPPING.select do |_mod, feature|
        feature.nil? || enabled_features.include?(feature)
      end.keys
    end

    private_class_method def self.with_full_url(endpoint, base_url)
      return endpoint if base_url.nil?

      endpoint.merge(full_url: "#{base_url}#{endpoint[:path]}")
    end
  end
end
