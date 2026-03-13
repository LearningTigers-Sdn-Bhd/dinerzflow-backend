# frozen_string_literal: true

module Restaurants
  class RestaurantFeaturePolicy < ApplicationPolicy
    def index?
      user.super_admin? || user.admin? || record_associated_with_user?
    end

    def show?
      user.super_admin? || user.admin? || record_associated_with_user?
    end

    def update?
      user.super_admin? || user.admin? || record_associated_with_user_as_owner?
    end

    def create?
      update?
    end

    def destroy?
      update?
    end

    private

    def record_associated_with_user?
      # record is the Restaurant or RestaurantFeature
      restaurant = record.is_a?(Restaurant) ? record : record.restaurant
      restaurant.restaurant_users.exists?(user_id: user.id)
    end

    def record_associated_with_user_as_owner?
      restaurant = record.is_a?(Restaurant) ? record : record.restaurant
      restaurant.restaurant_users.exists?(user_id: user.id, role: 'owner')
    end
  end
end
