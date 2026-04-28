# frozen_string_literal: true

module PosIntegrations
  class UnsyncCustomersJob < ApplicationJob
    queue_as :default

    def perform(restaurant_id)
      restaurant = Restaurant.find(restaurant_id)
      feature = restaurant.restaurant_features.find_by(feature: :pos_system_integration)

      return if feature.blank? || !feature.is_enabled

      brand = feature.config["brand_name"]

      # Find all synced IDs for this restaurant and this brand
      synced_ids = CustomerSyncedId.joins(:customer)
                                   .where(customers: { restaurant_id: restaurant_id })
                                   .where(brand_name: brand)

      count = synced_ids.count

      synced_ids.delete_all

      Rails.logger.info("Unsynced #{count} customers for restaurant #{restaurant_id} (brand: #{brand})")
    end
  end
end
