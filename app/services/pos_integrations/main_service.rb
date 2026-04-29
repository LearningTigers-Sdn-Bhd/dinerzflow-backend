# frozen_string_literal: true

module PosIntegrations
  class MainService
    include Errors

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

    def update_webhooks_enabled(enabled)
      is_enabled = [ true, "true" ].include?(enabled)

      @restaurant_feature.reload
      current_config = (@restaurant_feature.config || {}).deep_dup

      # Initialize webhooks structure if missing
      current_config["webhooks"] ||= { "enabled" => false, "features" => {} }

      # If disabling the master switch, cleanup all active webhooks from POS
      if is_enabled == false
        # Use a copy of the features keys to avoid mutation issues during iteration
        feature_names = (current_config.dig("webhooks", "features") || {}).keys
        feature_names.each do |f|
          unsubscribe_webhook(f)
          @restaurant_feature.reload # Get state after each unsubscribe
        end

        # Re-fetch the reloaded config after the loop
        current_config = (@restaurant_feature.config || {}).deep_dup
        current_config["webhooks"] ||= { "enabled" => false, "features" => {} }
      end

      # Update the master flag
      current_config["webhooks"]["enabled"] = is_enabled

      # Aggressively cleanup the legacy top-level key to prevent UI confusion
      current_config.delete("webhook_id")

      @restaurant_feature.update!(config: current_config)
      @config = current_config
    end

    def subscribe_webhook(feature_name = "customer_sync")
      @restaurant_feature.reload
      @config = @restaurant_feature.config || {}

      base_url = ENV["APP_BASE_URL"] || "https://api.dinerzflow.com"
      webhook_url = "#{base_url}/api/v2/webhooks/pos-integrations/#{brand}/#{@restaurant_feature.restaurant.public_id}"

      event_type = map_feature_to_event(feature_name)
      response = client.subscribe_webhook(webhook_url, event_type)
      webhook_id = response["id"]

      new_config = @config.deep_dup
      new_config["webhooks"] ||= { "enabled" => true, "features" => {} }
      new_config["webhooks"]["enabled"] = true # Auto-enable master if a feature is subscribed
      new_config["webhooks"]["features"][feature_name.to_s] = {
        "enabled" => true,
        "webhook_id" => webhook_id,
        "event_type" => event_type
      }

      # Aggressively cleanup legacy key
      new_config.delete("webhook_id")

      @restaurant_feature.update!(config: new_config)
      @config = new_config
      webhook_id
    end

    def unsubscribe_webhook(feature_name = "customer_sync")
      @restaurant_feature.reload
      @config = @restaurant_feature.config || {}

      webhooks = @config.dig("webhooks", "features") || {}
      webhook_data = webhooks[feature_name.to_s]

      # Try to find webhook_id in new or old structure
      webhook_id = webhook_data&.fetch("webhook_id", nil) || @config["webhook_id"]

      if webhook_id.present?
        begin
          client.unsubscribe_webhook(webhook_id)
        rescue StandardError => e
          Rails.logger.warn "Failed to delete webhook #{webhook_id} from POS for #{feature_name}: #{e.message}"
        end
      end

      # Update the config to reflect the unsubscription
      new_config = @config.deep_dup
      # Preserve existing master enabled state
      new_config["webhooks"] ||= { "enabled" => true, "features" => {} }

      # We set enabled to false and clear the ID rather than deleting the key,
      # which helps the frontend track the state change more reliably.
      new_config["webhooks"]["features"][feature_name.to_s] = {
        "enabled" => false,
        "webhook_id" => nil
      }

      # Cleanup legacy key
      new_config.delete("webhook_id")

      @restaurant_feature.update!(config: new_config)
      @config = new_config
    end

    def prepare_voucher_discount(customer_voucher)
      # Format: "{Voucher Name} : {CustomerVoucher Code} - {Random}"
      # Add a short random string to ensure uniqueness in case of retries
      # Loyverse has a strict 40 character limit on discount names
      base_name = "#{customer_voucher.voucher.name} : #{customer_voucher.code}"
      random_suffix = " - #{SecureRandom.alphanumeric(4).upcase}"

      # Truncate the base name if necessary to ensure the final string is <= 40 chars
      max_base_length = 40 - random_suffix.length
      truncated_base = base_name.length > max_base_length ? "#{base_name[0...(max_base_length - 3)]}..." : base_name

      discount_name = "#{truncated_base}#{random_suffix}"
      voucher_type = customer_voucher.voucher.voucher_type.to_s.upcase
      voucher_value = customer_voucher.voucher.value.to_f

      payload = {
        name: discount_name
      }

      store_ids = all_store_ids
      raise "No Loyverse stores available for discount creation" if store_ids.empty?

      payload[:stores] = store_ids

      # Standardize types for Loyverse
      if voucher_type == "FREE_ITEMS"
        payload[:type] = "FIXED_PERCENT"
        payload[:discount_percent] = 100.0
      elsif voucher_type == "PERCENTAGE"
        payload[:type] = "FIXED_PERCENT"
        payload[:discount_percent] = voucher_value
      elsif voucher_type == "FIXED" || voucher_type == "AMOUNT"
        payload[:type] = "FIXED_AMOUNT"
        payload[:discount_amount] = voucher_value
      else
        # Fallback to avoid error if unhandled
        payload[:type] = "FIXED_AMOUNT"
        payload[:discount_amount] = voucher_value
      end

      Rails.logger.info(
        "Preparing Loyverse voucher discount for restaurant_feature=#{@restaurant_feature.id} stores=#{store_ids.join(',')}"
      )

      client.create_discount(payload)
    end

    def cleanup_voucher_discount(loyverse_discount_id)
      client.delete_discount(loyverse_discount_id)
    rescue StandardError => e
      Rails.logger.error "Failed to cleanup Loyverse discount #{loyverse_discount_id}: #{e.message}"
    end

    private

    def map_feature_to_event(feature_name)
      case feature_name.to_s
      when "customer_sync"
        "customers.update"
      when "vouchers"
        "receipts.update" # Example for future use
      else
        raise UnsupportedBrandError, "Unsupported webhook feature: #{feature_name}"
      end
    end

    def brand
      @config["brand_name"]
    end

    def all_store_ids
      client.list_stores.filter_map { |store| store["id"] }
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
