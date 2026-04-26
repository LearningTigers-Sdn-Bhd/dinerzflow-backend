# frozen_string_literal: true

module Api
  module V2
    module Restaurants
      class RestaurantMembershipsController < Api::V2::BaseController
        before_action :set_membership, only: [ :show, :update, :destroy ]

        def index
          scope = RestaurantUser.includes(:user, :restaurant)

          if params[:restaurant_id].present?
            restaurant = Restaurant.find_by(public_id: params[:restaurant_id])
            return render_error(message: "Restaurant not found", status: :not_found) unless restaurant

            authorize restaurant, :index?, policy_class: ::Restaurants::RestaurantUserPolicy
            scope = scope.where(restaurant_id: restaurant.id)
          else
            authorize RestaurantUser, policy_class: ::Restaurants::RestaurantUserPolicy
          end

          scope = scope.joins(:user).where("users.name ILIKE :q OR users.email ILIKE :q", q: "%#{params[:q]}%") if params[:q].present?
          scope = scope.where(role: params[:role]) if params[:role].present? && params[:role] != "all"
          scope = apply_sort(scope, permitted: %w[created_at updated_at role], joined: { "name" => { join: :user, column: "users.name" } })

          @pagy, memberships = pagy(scope, page: pagination_params[:page], limit: pagination_params[:per_page] || 10)

          render_success(
            data: serialize_memberships(memberships),
            meta: pagy_metadata(@pagy)
          )
        end

        def show
          authorize @membership, policy_class: ::Restaurants::RestaurantUserPolicy
          render_success(data: serialize_membership(@membership))
        end

        def create
          restaurant_id = params.key?(:restaurant_membership) ? params.dig(:restaurant_membership, :restaurant_id) : params[:restaurant_id]
          restaurant = Restaurant.find_by(public_id: restaurant_id)
          return render_error(message: "Restaurant not found", status: :not_found) unless restaurant

          user = resolve_membership_user
          return if performed?

          membership = RestaurantUser.new(restaurant: restaurant, user: user, role: membership_create_params[:role].presence || :member)
          authorize membership, policy_class: ::Restaurants::RestaurantUserPolicy

          if membership.save
            render_success(data: serialize_membership(reload_membership(membership)), status: :created)
          else
            render_error(errors: membership.errors)
          end
        end

        def update
          desired_role = membership_update_params[:role]
          membership_for_authorization = @membership.dup
          membership_for_authorization.id = @membership.id
          membership_for_authorization.role = desired_role if desired_role.present?
          membership_for_authorization.define_singleton_method(:current_role_for_authorization) { @current_role_for_authorization }
          membership_for_authorization.instance_variable_set(:@current_role_for_authorization, @membership.role)

          authorize membership_for_authorization, policy_class: ::Restaurants::RestaurantUserPolicy

          if @membership.update(membership_update_params)
            render_success(data: serialize_membership(reload_membership(@membership)))
          else
            render_error(errors: @membership.errors)
          end
        end

        def destroy
          authorize @membership, policy_class: ::Restaurants::RestaurantUserPolicy
          @membership.destroy!
          render_success(data: { id: params[:id].to_i, deleted: true })
        end

        private

        def set_membership
          @membership = RestaurantUser.includes(:user, :restaurant).find(params[:id])
        end

        def membership_create_params
          p = params.key?(:restaurant_membership) ? params.require(:restaurant_membership) : params
          p.permit(:restaurant_id, :user_id, :email, :role)
        end

        def membership_update_params
          p = params.key?(:restaurant_membership) ? params.require(:restaurant_membership) : params
          role = p[:role]
          return {} if role.blank? || !RestaurantUser.roles.key?(role.to_s)

          { role: role }
        end

        def resolve_membership_user
          if membership_create_params[:email].present?
            user = User.find_by(email: membership_create_params[:email])
            return user if user

            render_error(message: "User not found", status: :not_found)
          else
            user = User.find_by(id: membership_create_params[:user_id])
            return user if user

            render_error(message: "User not found", status: :not_found)
          end
        end

        def serialize_memberships(memberships)
          Api::V2::Restaurants::RestaurantMembershipSerializer.new(memberships).serializable_hash
        end

        def serialize_membership(membership)
          Api::V2::Restaurants::RestaurantMembershipSerializer.new(membership).serializable_hash
        end

        def reload_membership(membership)
          RestaurantUser.includes(:user, :restaurant).find(membership.id)
        end
      end
    end
  end
end
