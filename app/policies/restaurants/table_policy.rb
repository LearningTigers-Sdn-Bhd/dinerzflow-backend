# frozen_string_literal: true

module Restaurants
  class TablePolicy < ApplicationPolicy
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
      # includes drag/reposition and maintenance status
      create?
    end

    def destroy?
      create?
    end

    class Scope < Scope
      def resolve
        if user.super_admin? || user.admin?
          scope.all
        else
          scope.joins(section: { restaurant: :restaurant_users }).where(restaurant_users: { user_id: user.id })
        end
      end
    end

    private

    def record_associated_with_user_as_any_role?
      return true if user.super_admin? || user.admin?
      
      if record.is_a?(Class)
        user.restaurant_users.exists?
      else
        record.section.restaurant.restaurant_users.exists?(user_id: user.id)
      end
    end

    def record_associated_with_user_as_admin_or_owner?
      return true if user.super_admin? || user.admin?
      
      if record.is_a?(Class)
        user.restaurant_users.exists?(role: ['admin', 'owner'])
      else
        record.section.restaurant.restaurant_users.exists?(user_id: user.id, role: ['admin', 'owner'])
      end
    end
  end
end
