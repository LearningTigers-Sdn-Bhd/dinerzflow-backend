# frozen_string_literal: true

module Restaurants
  class ReservationPolicy < ApplicationPolicy
    def index?
      user.super_admin? || user.admin? || record_associated_with_user?
    end

    def show?
      index?
    end

    def create?
      user.super_admin? || user.admin? || record_associated_with_user?
    end

    def suggest_tables?
      create?
    end

    def update?
      create?
    end

    def destroy?
      # Only Owner and Manager (restaurant_admin) can cancel/destroy
      # Plus Global admins
      user.super_admin? || user.admin? || record_associated_with_user_as_admin_or_owner?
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

    def record_associated_with_user?
      # For Class checks (authorize Reservation)
      # Pundit doesn't have the context of params[:restaurant_id] here automatically
      # However, for instance checks, we use the record
      if record.is_a?(Class)
        return user.restaurant_users.exists?
      end

      # For instance checks (authorize @reservation)
      restaurant = record.customer.restaurant
      restaurant.restaurant_users.exists?(user_id: user.id)
    end

    def record_associated_with_user_as_admin_or_owner?
      return false if record.is_a?(Class)

      restaurant = record.customer.restaurant
      restaurant.restaurant_users.exists?(user_id: user.id, role: ['admin', 'owner'])
    end
  end
end
