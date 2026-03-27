# frozen_string_literal: true

module Restaurants
  class VoucherEndpointPolicy < ApplicationPolicy
    def index?
      system_admin? || restaurant_owner?
    end

    def show?
      index?
    end

    private

    def system_admin?
      user.super_admin? || user.admin?
    end

    def restaurant_owner?
      return false unless record.is_a?(Restaurant)

      record.restaurant_users.exists?(user_id: user.id, role: "owner")
    end
  end
end
