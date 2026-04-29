# frozen_string_literal: true

module PosIntegrations
  module FeatureGate
    module_function

    def voucher_webhook_redemption_enabled?(restaurant)
      feature = restaurant.restaurant_features.find_by(feature: :pos_system_integration)

      feature&.enabled? &&
        feature.config["brand_name"].present? &&
        feature.config.dig("webhooks", "enabled") &&
        feature.config.dig("webhooks", "features", "vouchers", "enabled")
    end
  end
end
