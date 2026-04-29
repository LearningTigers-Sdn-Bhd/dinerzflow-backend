# frozen_string_literal: true

module PosIntegrations
  class LoyverseClientService
    BASE_URL = "https://api.loyverse.com/v1.0"

    def initialize(access_token)
      @access_token = access_token
    end

    # A simple GET request to check if the token is valid
    def ping
      response = connection.get("stores")
      response.success?
    rescue Faraday::Error => e
      Rails.logger.error("Loyverse API Connection Error: #{e.message}")
      false
    end

    def list_stores
      response = connection.get("stores")
      body = handle_response(response)
      body["stores"] || []
    end

    def list_customers(cursor: nil, limit: 50)
      params = { limit: limit }
      params[:cursor] = cursor if cursor.present?

      response = connection.get("customers", params)
      handle_response(response)
    end

    def create_customer(payload)
      response = connection.post("customers", payload)
      handle_response(response)
    end

    def subscribe_webhook(url, type)
      payload = {
        url: url,
        type: type,
        status: "ENABLED"
      }
      response = connection.post("webhooks", payload)
      handle_response(response)
    end

    def unsubscribe_webhook(webhook_id)
      response = connection.delete("webhooks/#{webhook_id}")
      handle_response(response)
    end

    def create_discount(payload)
      response = connection.post("discounts", payload)
      handle_response(response)
    end

    def delete_discount(discount_id)
      response = connection.delete("discounts/#{discount_id}")
      handle_response(response)
    end

    private

    def handle_response(response)
      if response.success?
        response.body
      else
        raise "Loyverse API Error: #{response.status} - #{response.body}"
      end
    end

    def connection
      @connection ||= Faraday.new(url: BASE_URL) do |f|
        f.request :json
        f.response :json # Automatically parses JSON responses
        f.headers["Authorization"] = "Bearer #{@access_token}"
        f.adapter Faraday.default_adapter
      end
    end
  end
end
