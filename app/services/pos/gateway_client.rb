# frozen_string_literal: true

require "net/http"

module Pos
  # Curlec by Razorpay. https://razorpay.com/docs/my/api/payments/payment-links
  class GatewayClient
    # The gateway did not answer, so what it did is not known.
    class Unreachable < Error; end

    HOST = "api.razorpay.com"
    NETWORK_ERRORS = [ SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError, EOFError, IOError ].freeze

    def self.valid_signature?(body, signature, secret)
      return false if secret.blank? || signature.blank?

      ActiveSupport::SecurityUtils.secure_compare(OpenSSL::HMAC.hexdigest("SHA256", secret, body), signature)
    end

    def initialize(profile)
      @profile = profile
    end

    # No customer details are sent.
    def create_link(sen:, reference:, description:, expires_at:)
      request(Net::HTTP::Post, "/v1/payment_links/", {
        amount: sen, currency: "MYR", reference_id: reference, description: description, expire_by: expires_at.to_i,
        accept_partial: false, notify: { sms: false, email: false }, reminder_enable: false
      })
    end

    def link(id)
      request(Net::HTTP::Get, "/v1/payment_links/#{id}")
    end

    def cancel_link(id)
      request(Net::HTTP::Post, "/v1/payment_links/#{id}/cancel")
    end

    # The gateway refunds once per key. https://razorpay.com/docs/my/api/refunds/normal-refunds-idempotent
    def refund(payment_id, sen:, key:)
      request(Net::HTTP::Post, "/v1/payments/#{payment_id}/refund", { amount: sen, receipt: key }, "X-Refund-Idempotency" => key)
    rescue Unreachable
      raise
    rescue Error => e
      # It knows this request already, but does not say how it ended.
      raise unless e.message.match?(/duplicate|idempotency/i)

      raise Unreachable, e.message
    end

    def refunds(payment_id)
      request(Net::HTTP::Get, "/v1/payments/#{payment_id}/refunds?count=100").fetch("items", [])
    end

    def refund_status(id)
      request(Net::HTTP::Get, "/v1/refunds/#{id}")
    end

    private

    def request(verb, path, body = nil, headers = {})
      message = verb.new(path, "Accept" => "application/json", "Content-Type" => "application/json", **headers)
      message.basic_auth(@profile.key_id, @profile.key_secret)
      message.body = body.to_json if body
      response = Net::HTTP.start(HOST, 443, use_ssl: true, open_timeout: 5, read_timeout: 15) { |http| http.request(message) }
      raise Error, "Curlec refused the login. Check the Key ID and secret." if response.is_a?(Net::HTTPUnauthorized)
      raise Unreachable, "Curlec has a problem. Try again." if [ Net::HTTPServerError, Net::HTTPTooManyRequests ].any? { |kind| response.is_a?(kind) }
      # The same request is still running there.
      raise Unreachable, "Curlec is still busy with this. Try again." if response.is_a?(Net::HTTPConflict)

      answer = JSON.parse(response.body.presence || "{}")
      return answer if response.is_a?(Net::HTTPSuccess)

      raise Error, "Curlec refused: #{answer.dig("error", "description") || "status #{response.code}"}"
    rescue JSON::ParserError
      raise Unreachable, "Curlec sent an answer that could not be read."
    rescue *NETWORK_ERRORS
      raise Unreachable, "Could not reach Curlec. Try again."
    end
  end
end
