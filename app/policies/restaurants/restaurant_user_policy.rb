# frozen_string_literal: true

module Restaurants
  class RestaurantUserPolicy < ApplicationPolicy
    def index?
      user.super_admin? || user.admin? || user_is_restaurant_admin?
    end

    def show?
      user.super_admin? || user.admin? || user_is_restaurant_admin? || record.user_id == user.id
    end

    def create?
      user.super_admin? || user.admin? || user_is_restaurant_admin?
    end

    def create_member?
      user.super_admin? || user.admin? || user_is_restaurant_admin?
    end

    def update?
      user.super_admin? || user.admin? || user_is_restaurant_admin?
    end

    def destroy?
      user.super_admin? || user.admin? || user_is_restaurant_admin?
    end

    private

    def user_is_restaurant_admin?
      restaurant = record.is_a?(RestaurantUser) ? record.restaurant : record
      return false unless restaurant.is_a?(Restaurant)
      
      restaurant.restaurant_users.exists?(user_id: user.id, role: ['admin', 'owner'])
    end
  end
end
