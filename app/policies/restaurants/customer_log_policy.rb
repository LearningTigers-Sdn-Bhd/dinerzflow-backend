# frozen_string_literal: true

module Restaurants
  class CustomerLogPolicy < ApplicationPolicy
    # system admin, restaurant owner, restaurant admin can view logs
    def index?
      system_admin? || restaurant_owner_or_admin?
    end

    # create is open for webhook usage (authenticated user still required via base controller)
    def create?
      true
    end

    private

    def system_admin?
      user.super_admin? || user.admin?
    end

    def restaurant_owner_or_admin?
      if record.is_a?(Class)
        user.restaurant_users.exists?(role: %w[owner admin])
      else
        record.customer.restaurant.restaurant_users.exists?(user_id: user.id, role: %w[owner admin])
      end
    end
  end
end
