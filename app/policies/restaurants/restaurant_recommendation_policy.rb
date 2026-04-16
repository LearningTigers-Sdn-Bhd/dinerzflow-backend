# frozen_string_literal: true

module Restaurants
  class RestaurantRecommendationPolicy < ApplicationPolicy
    def index?
      system_admin? || restaurant_member?
    end

    def show?
      system_admin? || restaurant_member?
    end

    def create?
      system_admin? || restaurant_owner_or_admin?
    end

    def update?
      system_admin? || restaurant_owner_or_admin?
    end

    def destroy?
      system_admin? || restaurant_owner_or_admin?
    end

    def reorder?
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
      if record.is_a?(Class)
        user.restaurant_users.exists?
      else
        record.restaurant.restaurant_users.exists?(user_id: user.id)
      end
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
