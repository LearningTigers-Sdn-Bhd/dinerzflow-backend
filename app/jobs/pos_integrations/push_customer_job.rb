# frozen_string_literal: true

module PosIntegrations
  class PushCustomerJob < ApplicationJob
    queue_as :default

    def perform(customer_id)
      customer = Customer.find(customer_id)
      restaurant = customer.restaurant
      feature = restaurant.restaurant_features.find_by(feature: :pos_system_integration)

      return if feature.blank? || !feature.is_enabled

      # Check if already synced
      brand = feature.config["brand_name"]
      return if CustomerSyncedId.exists?(customer: customer, brand_name: brand)

      service = PosIntegrations::MainService.new(feature)
      
      begin
        response = service.push_customer(customer)
        external_id = response["id"]

        if external_id.present?
          CustomerSyncedId.create!(
            customer: customer,
            brand_name: brand,
            external_id: external_id,
            metadata: response.except("id", "email", "phone_number")
          )
        end
      rescue => e
        Rails.logger.error("Failed to push customer #{customer_id} to POS: #{e.message}")
        # Optionally retry based on error type
      end
    end
  end
end
