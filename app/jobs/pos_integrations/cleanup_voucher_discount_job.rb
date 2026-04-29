# frozen_string_literal: true

module PosIntegrations
  class CleanupVoucherDiscountJob < ApplicationJob
    queue_as :default

    def perform(restaurant_id, discount_id)
      return if discount_id.blank?

      restaurant = Restaurant.find(restaurant_id)
      feature = restaurant.restaurant_features.find_by(feature: :pos_system_integration)
      return unless feature

      ::PosIntegrations::MainService.new(feature).cleanup_voucher_discount(discount_id)
    end
  end
end
