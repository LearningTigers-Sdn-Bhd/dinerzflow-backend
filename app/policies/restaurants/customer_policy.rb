# frozen_string_literal: true

module Restaurants
  class CustomerPolicy < ApplicationPolicy
    # All users associated with the restaurant can view and manage customers
    def index?
      system_admin? || restaurant_member?
    end

    def show?
      system_admin? || restaurant_member?
    end

    def create?
      system_admin? || restaurant_member?
    end

    def validate?
      create?
    end

    def update?
      system_admin? || restaurant_member?
    end

    # archive / restore: system admin, restaurant owner, restaurant admin
    def destroy?
      system_admin? || restaurant_owner_or_admin?
    end

    def restore?
      destroy?
    end

    def bulk_archive?
      destroy?
    end

    def bulk_restore?
      restore?
    end

    # force_delete: system admin and restaurant owner only
    def force_delete?
      system_admin? || restaurant_owner?
    end

    def bulk_force_delete?
      force_delete?
    end

    def assign_label?
      update?
    end

    def remove_label?
      update?
    end

    class Scope < Scope
      def resolve
        if user.super_admin? || user.admin?
          scope.all
        else
          scope.joins(:restaurant).where(
            restaurants: { id: user.restaurant_users.select(:restaurant_id) }
          )
        end
      end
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
      record.restaurant.restaurant_users.exists?(user_id: user.id)
    end

    def restaurant_owner_or_admin?
      if record.is_a?(Class)
        user.restaurant_users.exists?(role: %w[owner admin])
      else
        record.restaurant.restaurant_users.exists?(user_id: user.id, role: %w[owner admin])
      end
    end

    def restaurant_owner?
      if record.is_a?(Class)
        user.restaurant_users.exists?(role: "owner")
      else
        record.restaurant.restaurant_users.exists?(user_id: user.id, role: "owner")
      end
    end
  end
end
