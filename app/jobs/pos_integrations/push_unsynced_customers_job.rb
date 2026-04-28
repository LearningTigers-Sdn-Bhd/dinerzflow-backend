# frozen_string_literal: true

module PosIntegrations
  class PushUnsyncedCustomersJob < ApplicationJob
    queue_as :default

    def perform(restaurant_id)
      restaurant = Restaurant.find(restaurant_id)
      feature = restaurant.restaurant_features.find_by(feature: :pos_system_integration)

      return if feature.blank? || !feature.is_enabled

      brand = feature.config["brand_name"]

      # Find customers in this restaurant who don't have a synced ID for the current brand
      unsynced_customers = restaurant.customers
                                     .left_outer_joins(:customer_synced_ids)
                                     .where("customer_synced_ids.id IS NULL OR customer_synced_ids.brand_name != ?", brand)
                                     .distinct

      unsynced_customers.find_each do |customer|
        PosIntegrations::PushCustomerJob.perform_later(customer.id)
      end
    end
  end
end
