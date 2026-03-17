# frozen_string_literal: true

module Restaurants
  class ReservationPolicy < ApplicationPolicy
    def index?
      system_admin? || restaurant_member?
    end

    def show?
      system_admin? || restaurant_member?
    end

    def create?
      system_admin? || restaurant_member?
    end

    def suggest_tables?
      create?
    end

    def update?
      create?
    end

    def extend_duration?
      update?
    end

    def destroy?
      # Only Owner and Manager (restaurant_admin) can cancel/destroy
      # Plus Global admins
      system_admin? || restaurant_owner_or_admin?
    end

    class Scope < Scope
      def resolve
        if user.super_admin? || user.admin?
          scope.all
        else
          # Filtered to restaurants the user belongs to
          scope.joins(customer: { restaurant: :restaurant_users }).where(restaurant_users: { user_id: user.id })
        end
      end
    end

    private

    def system_admin?
      user.super_admin? || user.admin?
    end

    # For collection actions, the controller passes @restaurant as the record.
    # For member actions, the controller passes @reservation as the record.
    def restaurant_member?
      restaurant = resolve_restaurant
      return false if restaurant.nil?

      restaurant.restaurant_users.exists?(user_id: user.id)
    end

    def restaurant_owner_or_admin?
      restaurant = resolve_restaurant
      return false if restaurant.nil?

      restaurant.restaurant_users.exists?(user_id: user.id, role: %w[admin owner])
    end

    # Resolves the restaurant regardless of whether the record is:
    #   - a Restaurant instance (passed from collection actions via authorize @restaurant)
    #   - a Reservation instance (passed from member actions via authorize @reservation)
    def resolve_restaurant
      case record
      when Restaurant
        record
      when Reservation
        record.customer.restaurant
      end
    end
  end
end
