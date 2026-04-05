# frozen_string_literal: true

module Restaurants
  class WebhookEndpointPolicy < ApplicationPolicy
    class Scope < ApplicationPolicy::Scope
      def resolve
        scope.all
      end
    end

    def index?
      system_admin? || restaurant_owner_or_admin?
    end

    def show?
      index?
    end

    private

    def system_admin?
      user.super_admin? || user.admin?
    end

    def restaurant_owner_or_admin?
      return false unless record.is_a?(Restaurant)

      record.restaurant_users.exists?(user_id: user.id, role: %w[admin owner])
    end
  end
end
