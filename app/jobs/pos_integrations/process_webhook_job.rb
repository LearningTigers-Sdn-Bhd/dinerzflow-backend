# frozen_string_literal: true

module PosIntegrations
  class ProcessWebhookJob < ApplicationJob
    queue_as :default

    def perform(restaurant_id, brand, event_type, data)
      restaurant = Restaurant.find(restaurant_id)

      case event_type
      when "customers.created"
        sync_service = PosIntegrations::CustomerSyncService.new(restaurant, brand)
        sync_service.sync(data)
      else
        Rails.logger.info "PosIntegrations::ProcessWebhookJob: Unhandled event type '#{event_type}' for brand '#{brand}'"
      end
    end
  end
end
