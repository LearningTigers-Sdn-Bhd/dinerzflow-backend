# frozen_string_literal: true

module Restaurants
  class PosIntegrationPolicy < ApplicationPolicy
    def show?
      system_admin? || restaurant_owner_or_admin?
    end

    def update?
      system_admin? || restaurant_owner?
    end

    def sync?
      show?
    end

    def unsync?
      update?
    end

    private

    def system_admin?
      user.super_admin? || user.admin?
    end

    def restaurant_owner_or_admin?
      restaurant = record.is_a?(Restaurant) ? record : record.restaurant
      restaurant.restaurant_users.exists?(user_id: user.id, role: %w[owner admin])
    end

    def restaurant_owner?
      restaurant = record.is_a?(Restaurant) ? record : record.restaurant
      restaurant.restaurant_users.exists?(user_id: user.id, role: "owner")
    end
  end
end
