# frozen_string_literal: true

module Restaurants
  # The record is always the restaurant.
  class PosPolicy < ApplicationPolicy
    # Take orders, take payment, run the shift and the kitchen screen.
    def operate?
      system_admin? || record.restaurant_users.exists?(user_id: user.id)
    end

    # Edit the menu, discount, void sent items, refund, and see reports.
    def manage?
      system_admin? || record.restaurant_users.exists?(user_id: user.id, role: %w[admin owner])
    end

    private

    def system_admin?
      user.super_admin? || user.admin?
    end
  end
end
