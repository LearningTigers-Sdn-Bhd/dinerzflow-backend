# frozen_string_literal: true

module Restaurants
  class RestaurantPolicy < ApplicationPolicy
    def index?
      user.super_admin? || user.admin? || user.organizer? || user.member?
    end

    def show?
      user.super_admin? || user.admin? || record_associated_with_user?
    end

    def create?
      user.super_admin? || user.admin?
    end

    def update?
      user.super_admin? || user.admin? || record_associated_with_user_as_owner?
    end

    def destroy?
      user.super_admin? || user.admin? || record_associated_with_user_as_owner?
    end

    def restore?
      destroy?
    end

    def force_delete?
      user.super_admin?
    end

    def bulk_archive?
      destroy?
    end

    def bulk_restore?
      destroy?
    end

    def bulk_force_delete?
      user.super_admin?
    end

    class Scope < Scope
      def resolve
        if user.super_admin? || user.admin?
          scope.all
        else
          # For regular users (organizers/members), show restaurants they are assigned to
          scope.joins(:restaurant_users).where(restaurant_users: { user_id: user.id })
        end
      end
    end

    private

    def record_associated_with_user?
      record.restaurant_users.exists?(user_id: user.id)
    end

    def record_associated_with_user_as_owner?
      record.restaurant_users.exists?(user_id: user.id, role: 'owner')
    end
  end
end
