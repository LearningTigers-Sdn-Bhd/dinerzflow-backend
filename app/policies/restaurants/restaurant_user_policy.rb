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
      manage_membership_role?(record.role)
    end

    def create_member?
      user.super_admin? || user.admin? || user_is_restaurant_admin?
    end

    def update?
      return true if user.super_admin? || user.admin?

      current_role = current_record_role
      desired_role = record.role

      manage_membership_role?(current_role) && manage_membership_role?(desired_role)
    end

    def destroy?
      manage_membership_role?(current_record_role)
    end

    private

    def user_is_restaurant_admin?
      restaurant = record.is_a?(RestaurantUser) ? record.restaurant : record
      return false unless restaurant.is_a?(Restaurant)

      restaurant.restaurant_users.exists?(user_id: user.id, role: [ "admin", "owner" ])
    end

    def current_record_role
      if record.respond_to?(:current_role_for_authorization)
        record.current_role_for_authorization
      else
        record.role
      end
    end

    def manage_membership_role?(role)
      return true if user.super_admin? || user.admin?

      restaurant = record.is_a?(RestaurantUser) ? record.restaurant : record
      return false unless restaurant.is_a?(Restaurant)

      membership = restaurant.restaurant_users.find_by(user_id: user.id)
      return false unless membership

      case membership.role
      when "owner"
        %w[admin member].include?(role.to_s)
      when "admin"
        role.to_s == "member"
      else
        false
      end
    end
  end
end
