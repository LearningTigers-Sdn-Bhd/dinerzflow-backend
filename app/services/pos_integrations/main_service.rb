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

    def subscribe_customers_created
      # We'll need a way to determine the base URL for the webhook.
      # For now, we assume it's passed via ENV or config.
      base_url = ENV["APP_BASE_URL"] || "https://api.dinerzflow.com"
      webhook_url = "#{base_url}/api/v2/webhooks/pos-integrations/#{brand}/#{@restaurant_feature.restaurant.public_id}"

      response = client.subscribe_webhook(webhook_url, "customers.created")
      webhook_id = response["id"]

      # Update the feature config with the webhook_id
      new_config = @config.merge("webhook_id" => webhook_id)
      @restaurant_feature.update!(config: new_config)

      webhook_id
    end

    def unsubscribe_customers_created
      webhook_id = @config["webhook_id"]
      return if webhook_id.blank?

      client.unsubscribe_webhook(webhook_id)

      # Remove the webhook_id from the feature config
      new_config = @config.except("webhook_id")
      @restaurant_feature.update!(config: new_config)
    end

    private

    def brand
      @config["brand_name"]
    end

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
