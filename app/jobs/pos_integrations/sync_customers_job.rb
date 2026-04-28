# frozen_string_literal: true

module PosIntegrations
  class SyncCustomersJob < ApplicationJob
    queue_as :default

    def perform(restaurant_id, cursor = nil)
      restaurant = Restaurant.find(restaurant_id)
      feature = restaurant.restaurant_features.find_by(feature: :pos_system_integration)

      return if feature.blank? || !feature.is_enabled

      service = PosIntegrations::MainService.new(feature)
      brand = feature.config["brand_name"]
      
      response = service.pull_customers(cursor: cursor)
      customers = response["customers"] || []
      
      sync_service = PosIntegrations::CustomerSyncService.new(restaurant, brand)
      
      customers.each do |ext_customer|
        sync_service.sync(ext_customer)
      end

      # Handle pagination
      next_cursor = response["cursor"]
      SyncCustomersJob.perform_later(restaurant_id, next_cursor) if next_cursor.present?
    end
  end
end
