# frozen_string_literal: true

module Api
  module V2
    class WebhookIntegrationsController < BaseController
      include Api::V2::RestaurantScoped

      IntegrationResource = Struct.new(:feature, :webhook_url, keyword_init: true)

      before_action :set_restaurant
      before_action :set_feature, only: :update

      def index
        authorize @restaurant, :index?, policy_class: ::Restaurants::WebhookIntegrationPolicy

        webhooks_by_feature = @restaurant.webhook_integrations.index_by(&:feature)
        integrations = supported_features.map do |feature|
          build_integration_resource(feature: feature, webhook_url: webhooks_by_feature[feature]&.webhook_url)
        end

        render_success(data: Api::V2::WebhookIntegrationSerializer.new(integrations).serializable_hash)
      end

      def update
        authorize @restaurant, :update?, policy_class: ::Restaurants::WebhookIntegrationPolicy

        webhook_url = normalized_webhook_url

        if webhook_url.nil?
          @restaurant.webhook_integrations.find_by(feature: @feature)&.destroy
          return render_success(data: serialize_integration(feature: @feature, webhook_url: nil))
        end

        webhook_integration = @restaurant.webhook_integrations.find_or_initialize_by(feature: @feature)
        webhook_integration.webhook_url = webhook_url

        if webhook_integration.save
          render_success(data: serialize_integration(feature: @feature, webhook_url: webhook_url))
        else
          render_error(errors: webhook_integration.errors)
        end
      end

      private

      def set_feature
        @feature = params[:feature].to_s
        return if supported_features.include?(@feature)

        render_error(
          errors: [ { code: "invalid", field: "feature", message: "Feature is not supported" } ],
          status: :unprocessable_content
        )
      end

      def supported_features
        @supported_features ||= begin
          enabled_features = @restaurant.enabled_restaurant_features.pluck(:feature)

          WebhookIntegration.features.keys.reject do |feature|
            feature == "table_reservation" && !enabled_features.include?("table_reservation")
          end
        end
      end

      def normalized_webhook_url
        params.require(:webhook_integration).permit(:webhook_url)[:webhook_url].presence
      end

      def build_integration_resource(feature:, webhook_url:)
        IntegrationResource.new(feature: feature, webhook_url: webhook_url)
      end

      def serialize_integration(feature:, webhook_url:)
        Api::V2::WebhookIntegrationSerializer.new(build_integration_resource(feature: feature, webhook_url: webhook_url)).serializable_hash
      end
    end
  end
end
