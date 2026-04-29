# frozen_string_literal: true

module Api
  module V2
    module Webhooks
      class PosIntegrationsController < BaseController
        include ::PosIntegrations::Errors

        # POS webhooks don't support API keys in the URL or custom headers
        skip_before_action :authenticate_request!
        skip_before_action :authorize_restaurant_access

        before_action :set_restaurant_from_public_id

        def handle
          brand = params[:brand]

          # Check if webhooks are enabled for this restaurant
          pos_feature = @restaurant.restaurant_features.find_by(feature: :pos_system_integration)
          unless pos_feature&.config&.dig("webhooks", "enabled")
            # If the old structure is used (webhook_id present), we treat it as enabled for backward compatibility
            unless pos_feature&.config&.dig("webhook_id")
              return render_success(data: { message: "Webhooks are disabled for this restaurant" })
            end
          end

          strategy = ::PosIntegrations::Webhooks::StrategyFactory.build(brand, @restaurant, request)
          strategy.verify_signature!

          events = strategy.normalize_events
          events.each do |event|
            ::PosIntegrations::ProcessWebhookJob.perform_later(
              @restaurant.id,
              brand,
              event[:type],
              event[:data]
            )
          end

          render_success(data: { message: "#{events.size} event(s) queued for processing" })
        rescue UnsupportedBrandError => e
          render_error(message: e.message, status: :unprocessable_content)
        rescue SignatureVerificationError => e
          render_error(message: e.message, status: :unauthorized)
        rescue StandardError => e
          Rails.logger.error "POS Webhook Error: #{e.message}\n#{e.backtrace.join("\n")}"
          render_error(message: "An error occurred while processing the webhook", status: :internal_server_error)
        end

        private

        def set_restaurant_from_public_id
          @restaurant = Restaurant.find_by!(public_id: params[:restaurant_public_id])
        rescue ActiveRecord::RecordNotFound
          render_error(message: "Restaurant not found", status: :not_found)
        end
      end
    end
  end
end
