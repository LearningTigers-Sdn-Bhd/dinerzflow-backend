# frozen_string_literal: true

module Restaurants
  class VoucherBatchPolicy < ApplicationPolicy
    def index?
      user.super_admin? || user.admin? || record_associated_with_user?
    end

    def show?
      index?
    end

    def resend?
      user.super_admin? || user.admin? || record_associated_with_user_as_admin_or_owner?
    end

    def bulk_resend?
      resend?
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

    def record_associated_with_user?
      record.restaurant.restaurant_users.exists?(user_id: user.id)
    end

    def record_associated_with_user_as_admin_or_owner?
      record.restaurant.restaurant_users.exists?(user_id: user.id, role: [ "admin", "owner" ])
    end
  end
end
