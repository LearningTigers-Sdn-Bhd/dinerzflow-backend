# frozen_string_literal: true

module Api
  module V2
    module Webhooks
      class PosIntegrationsController < BaseController
        # Loyverse webhooks don't support API keys in the URL or custom headers
        # We use signature verification instead.
        skip_before_action :authenticate_request!
        skip_before_action :authorize_restaurant_access

        before_action :set_restaurant_from_public_id
        before_action :verify_loyverse_signature, if: -> { params[:brand] == "loyverse" }

        def handle
          brand = params[:brand]

          case brand
          when "loyverse"
            process_loyverse_webhook
          else
            render_error(message: "Unsupported POS brand", status: :unprocessable_content)
          end
        end

        private

        def set_restaurant_from_public_id
          @restaurant = Restaurant.find_by!(public_id: params[:restaurant_public_id])
        rescue ActiveRecord::RecordNotFound
          render_error(message: "Restaurant not found", status: :not_found)
        end

        def process_loyverse_webhook
          # Loyverse sends the event type in the JSON body: { "type": "customers.update" }
          # and the data in a "customers" array.
          event_type = params[:type]
          customers = params[:customers] || []

          case event_type
          when "customers.update", "customers.created"
            customers.each do |customer_data|
              ::PosIntegrations::ProcessWebhookJob.perform_later(
                @restaurant.id,
                "loyverse",
                "customers.created",
                customer_data.to_unsafe_h
              )
            end
            render_success(data: { message: "#{customers.size} customer(s) queued for sync" })
          else
            # We might receive other events if we subscribe to them later
            render_success(data: { message: "Event ignored" })
          end
        end

        def verify_loyverse_signature
          signature = request.headers["X-Loyverse-Signature"] || request.headers["x-loyverse-signature"]

          if signature.blank?
            Rails.logger.info "No Loyverse signature received. Proceeding anyway (typical for Personal Access Tokens)."
            return true
          end

          secret = ENV["LOYVERSE_WEBHOOK_SECRET"]
          if secret.blank?
            Rails.logger.warn "LOYVERSE_WEBHOOK_SECRET is not set. Skipping signature verification."
            return true
          end

          payload = request.raw_post
          computed_signature = OpenSSL::HMAC.hexdigest("SHA1", secret, payload)

          unless Rack::Utils.secure_compare(signature.to_s, computed_signature)
            render_error(message: "Invalid signature", status: :unauthorized)
          end
        end
      end
    end
  end
end
