# frozen_string_literal: true

module VoucherEndpoints
  class Registry
    DEFINITIONS = [
      ::VoucherEndpoints::Definitions::Basic,
      ::VoucherEndpoints::Definitions::Distributions,
      ::VoucherEndpoints::Definitions::Redeems
    ].freeze

    def self.all(base_url: nil)
      endpoints.map { |ep| with_full_url(ep, base_url) }
    end

    def self.find_by_slug(slug, base_url: nil)
      endpoint = endpoints.find { |ep| ep[:slug] == slug }
      return nil unless endpoint

      with_full_url(endpoint, base_url)
    end

    def self.endpoints
      @endpoints ||= DEFINITIONS.flat_map { |mod| mod::ENDPOINTS }
    end

    private_class_method def self.with_full_url(endpoint, base_url)
      return endpoint if base_url.nil?

      endpoint.merge(full_url: "#{base_url}#{endpoint[:path]}")
    end
  end
end
