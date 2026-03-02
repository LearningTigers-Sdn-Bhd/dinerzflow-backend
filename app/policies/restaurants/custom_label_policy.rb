# frozen_string_literal: true

module Restaurants
  class CustomLabelPolicy < ApplicationPolicy
    def index?
      system_admin? || restaurant_member?
    end

    def show?
      system_admin? || restaurant_member?
    end

    # create, update, destroy: system admin, restaurant owner, restaurant admin
    def create?
      system_admin? || restaurant_owner_or_admin?
    end

    def update?
      system_admin? || restaurant_owner_or_admin?
    end

    def destroy?
      system_admin? || restaurant_owner_or_admin?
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
  end
end
