# frozen_string_literal: true

module Restaurants
  class SectionPolicy < ApplicationPolicy
    def index?
      user.super_admin? || user.admin? || record_associated_with_user_as_any_role?
    end

    def show?
      index?
    end

    def create?
      user.super_admin? || user.admin? || record_associated_with_user_as_admin_or_owner?
    end

    def update?
      create?
    end

    def destroy?
      # Only Owner can delete sections
      user.super_admin? || user.admin? || record_associated_with_user_as_owner?
    end

    class Scope < Scope
      def resolve
        if user.super_admin? || user.admin?
          scope.all
        else
          scope.joins(restaurant: :restaurant_users).where(restaurant_users: { user_id: user.id })
        end
      end
    end

    private

    def record_associated_with_user_as_any_role?
      return true if user.super_admin? || user.admin?
      
      restaurant = record.is_a?(Class) ? nil : record.restaurant
      if restaurant
        restaurant.restaurant_users.exists?(user_id: user.id)
      else
        user.restaurant_users.exists?
      end
    end

    def record_associated_with_user_as_admin_or_owner?
      return true if user.super_admin? || user.admin?
      
      restaurant = record.is_a?(Class) ? nil : record.restaurant
      if restaurant
        restaurant.restaurant_users.exists?(user_id: user.id, role: ['admin', 'owner'])
      else
        user.restaurant_users.exists?(role: ['admin', 'owner'])
      end
    end

    def record_associated_with_user_as_owner?
      return true if user.super_admin? || user.admin?
      
      restaurant = record.is_a?(Class) ? nil : record.restaurant
      if restaurant
        restaurant.restaurant_users.exists?(user_id: user.id, role: 'owner')
      else
        user.restaurant_users.exists?(role: 'owner')
      end
    end
  end
end
