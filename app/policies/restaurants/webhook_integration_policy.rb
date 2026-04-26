# frozen_string_literal: true

module Restaurants
  class WebhookIntegrationPolicy < ApplicationPolicy
    def index?
      system_admin? || record_associated_with_user_as_owner?
    end

    def update?
      index?
    end

    private

    def system_admin?
      user.super_admin? || user.admin?
    end

    def record_associated_with_user_as_owner?
      return false unless record.is_a?(Restaurant)

      record.restaurant_users.exists?(user_id: user.id, role: "owner")
    end
  end
end
