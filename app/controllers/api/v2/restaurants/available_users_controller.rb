# frozen_string_literal: true

module Api
  module V2
    module Restaurants
      class AvailableUsersController < Api::V2::Restaurants::BaseController
        def index
          authorize @restaurant, :create_member?, policy_class: ::Restaurants::RestaurantUserPolicy

          scope = User.where(role: :member).where.not(id: @restaurant.users.select(:id))
          scope = scope.where("name ILIKE :q OR email ILIKE :q OR phone_number ILIKE :q", q: "%#{params[:q]}%") if params[:q].present?
          scope = apply_sort(scope, permitted: %w[created_at updated_at name email])

          render_success(data: Api::V2::Restaurants::UserSummarySerializer.new(scope).serializable_hash)
        end

        private

        def restaurant_scope_identifier
          params[:restaurant_id] || params[:id]
        end
      end
    end
  end
end
