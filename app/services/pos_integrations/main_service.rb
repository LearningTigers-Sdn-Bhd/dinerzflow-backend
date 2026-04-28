# frozen_string_literal: true

module PosIntegrations
  class MainService
    class UnsupportedBrandError < StandardError; end
    class MissingConfigError < StandardError; end

    def initialize(restaurant_feature)
      @restaurant_feature = restaurant_feature
      @config = @restaurant_feature.config || {}
    end

    # Routes the ping request to the appropriate client
    def ping
      return false if @config["brand_name"].blank?

      client.ping
    rescue UnsupportedBrandError, MissingConfigError => e
      Rails.logger.warn("POS Sync Ping Failed: #{e.message}")
      false
    end

    def pull_customers(cursor: nil)
      client.list_customers(cursor: cursor)
    end

    def push_customer(customer)
      payload = map_customer_for_pos(customer)
      client.create_customer(payload)
    end

    private

    def map_customer_for_pos(customer)
      # Common mapping for most POS systems (names, email, phone)
      {
        name: customer.name,
        email: customer.email,
        phone_number: customer.phone,
        note: "Synced from DinerzFlow"
      }.compact
    end

    def client
      brand = @config["brand_name"]

      case brand
      when "loyverse"
        access_token = @config["access_token"]
        raise MissingConfigError, "Loyverse requires an access_token" if access_token.blank?

        LoyverseClientService.new(access_token)
      else
        raise UnsupportedBrandError, "Unsupported POS brand: #{brand}"
      end
    end
  end
end
