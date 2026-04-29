# frozen_string_literal: true

module PosIntegrations
  module Webhooks
    class LoyverseStrategy < BaseStrategy
      def verify_signature!
        signature = request.headers["X-Loyverse-Signature"] || request.headers["x-loyverse-signature"]

        # Typical for Personal Access Tokens, skip if missing but log
        if signature.blank?
          Rails.logger.info "No Loyverse signature received for restaurant #{restaurant.id}."
          return true
        end

        secret = ENV["LOYVERSE_WEBHOOK_SECRET"]
        return true if secret.blank? # Skip if no secret configured

        payload = request.raw_post
        computed_signature = OpenSSL::HMAC.hexdigest("SHA1", secret, payload)

        unless Rack::Utils.secure_compare(signature.to_s, computed_signature)
          raise Errors::SignatureVerificationError, "Invalid Loyverse signature"
        end
      end

      def normalize_events
        # Loyverse sends the event type in the JSON body: { "type": "customers.update" }
        # and the data in an array (e.g. "customers")
        event_type = params[:type]

        # Determine which data key to look for based on type
        data_key = case event_type
        when /^customers\./ then :customers
        when /^receipts\./ then :receipts
        else nil
        end

        items = params[data_key] || []
        items = [ items ] unless items.is_a?(Array)

        items.map do |data|
          {
            type: event_type,
            data: data.respond_to?(:to_unsafe_h) ? data.to_unsafe_h : data.to_h
          }
        end
      end
    end
  end
end
