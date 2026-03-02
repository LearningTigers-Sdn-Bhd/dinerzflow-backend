# frozen_string_literal: true

module Restaurants
  class CustomerLabelPolicy < ApplicationPolicy
    def create?
      system_admin? || restaurant_member?
    end

    def update?
      system_admin? || restaurant_member?
    end

    def destroy?
      system_admin? || restaurant_member?
    end

    private

    def system_admin?
      user.super_admin? || user.admin?
    end

    def restaurant_member?
      record.is_a?(Class) ? user_has_any_restaurant_role? : record_associated_with_user?
    end

    def user_has_any_restaurant_role?
      user.restaurant_users.exists?
    end

    def record_associated_with_user?
      record.customer.restaurant.restaurant_users.exists?(user_id: user.id)
    end
  end
end
