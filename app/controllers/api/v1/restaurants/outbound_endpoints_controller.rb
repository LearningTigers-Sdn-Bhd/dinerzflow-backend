# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      class OutboundEndpointsController < Api::V1::BaseController
        before_action :set_restaurant

        # GET /api/v1/restaurants/:restaurant_id/outbound_endpoints
        def index
          authorize @restaurant, policy_class: ::Restaurants::OutboundWebhookPolicy

          webhooks = @restaurant.outbound_webhooks.index_by(&:feature)
          enabled_features = @restaurant.restaurant_features.pluck(:feature)

          data = OutboundWebhook.features.keys.reject do |feature|
            feature == "table_reservation" && !enabled_features.include?("table_reservation")
          end.map do |feature|
            {
              feature: feature,
              webhook_url: webhooks[feature]&.webhook_url
            }
          end

          render_success(data: data)
        end

        # PATCH/PUT /api/v1/restaurants/:restaurant_id/outbound_endpoints
        def update
          authorize @restaurant, policy_class: ::Restaurants::OutboundWebhookPolicy

          feature = outbound_webhook_params[:feature]
          webhook_url = outbound_webhook_params[:webhook_url]

          outbound_webhook = @restaurant.outbound_webhooks.find_or_initialize_by(feature: feature)
          outbound_webhook.webhook_url = webhook_url

          if outbound_webhook.save
            render_success(data: { feature: feature, webhook_url: webhook_url })
          else
            render_error(errors: outbound_webhook.errors.full_messages, status: :unprocessable_content)
          end
        end

        private

        def set_restaurant
          @restaurant = Restaurant.kept.find_by!(public_id: params[:restaurant_id])
        end

        def outbound_webhook_params
          params.require(:outbound_webhook).permit(:feature, :webhook_url)
        end
      end
    end
  end
end
