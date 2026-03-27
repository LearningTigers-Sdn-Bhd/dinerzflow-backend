# frozen_string_literal: true

module Restaurants
  class VoucherPolicy < ApplicationPolicy
    def index?
      user.super_admin? || user.admin? || record_associated_with_user?
    end

    def analytics?
      index?
    end

    def ownership?
      index?
    end

    def redeem?
      index?
    end

    def show?
      user.super_admin? || user.admin? || record_associated_with_user?
    end

    def create?
      user.super_admin? || user.admin? || record_associated_with_user_as_admin_or_owner?
    end

    def update?
      user.super_admin? || user.admin? || record_associated_with_user_as_admin_or_owner?
    end

    def destroy?
      user.super_admin? || user.admin? || record_associated_with_user_as_owner?
    end

    def restore?
      destroy?
    end

    def force_delete?
      user.super_admin? || user.admin?
    end

    def bulk_archive?
      destroy?
    end

    def bulk_restore?
      destroy?
    end

    def distribute?
      update?
    end

    def bulk_toggle_public?
      update?
    end

    def bulk_force_delete?
      user.super_admin? || user.admin?
    end

    class Scope < Scope
      def resolve
        if user.super_admin? || user.admin?
          scope.all
        else
          # For regular users (organizers/members), show vouchers of restaurants they are assigned to
          scope.joins(restaurant: :restaurant_users).where(restaurant_users: { user_id: user.id })
        end
      end
    end

    private

    def record_associated_with_user?
      record.restaurant.restaurant_users.exists?(user_id: user.id)
    end

    def record_associated_with_user_as_admin_or_owner?
      record.restaurant.restaurant_users.exists?(user_id: user.id, role: [ "admin", "owner" ])
    end

    def record_associated_with_user_as_owner?
      record.restaurant.restaurant_users.exists?(user_id: user.id, role: "owner")
    end
  end
end
