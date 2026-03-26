# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      class RestaurantAssignmentsController < BaseController
        before_action :set_assignment, only: [ :show, :update, :destroy ]

        def index
          # Allow filtering by restaurant_id (id or public_id)
          scope = RestaurantUser.all

          if params[:restaurant_id].present?
            restaurant = Restaurant.find_by(public_id: params[:restaurant_id]) || Restaurant.find_by(id: params[:restaurant_id])

            if restaurant
              scope = scope.where(restaurant_id: restaurant.id)
              authorize restaurant, :index?, policy_class: ::Restaurants::RestaurantUserPolicy
            else
              render_error(message: "Restaurant not found", status: :not_found)
              return
            end
          else
            authorize RestaurantUser, policy_class: ::Restaurants::RestaurantUserPolicy
          end

          # Filtering by user name or email
          if params[:q].present?
            scope = scope.joins(:user).where("users.name ILIKE :q OR users.email ILIKE :q", q: "%#{params[:q]}%")
          end

          # Role Filtering
          if params[:role].present? && params[:role] != "all"
            scope = scope.where(role: params[:role])
          end

          # Sorting
          scope = apply_sort(
            scope,
            permitted: %w[created_at updated_at role],
            joined: { "name" => { join: :user, column: "users.name" } }
          )

          # Pagination
          @pagy, @assignments = pagy(scope, limit: params[:per_page] || 10)

          render_success(
            data: @assignments.map { |a| assignment_payload(a) },
            meta: pagy_metadata(@pagy)
          )
        end

        def create_member
          restaurant = Restaurant.find_by(public_id: params[:restaurant_id]) || Restaurant.find_by(id: params[:restaurant_id])

          if restaurant.nil?
            render_error(message: "Restaurant not found", status: :not_found)
            return
          end

          # Pundit check - can the current user create a member for this restaurant?
          authorize restaurant, :create_member?, policy_class: ::Restaurants::RestaurantUserPolicy

          ActiveRecord::Base.transaction do
            @user = User.new(member_user_params)
            # Default role for new users created this way is member
            @user.role = :member

            if @user.save
              @assignment = RestaurantUser.new(
                restaurant: restaurant,
                user: @user,
                role: params[:role] || :member
              )

              if @assignment.save
                render_success(
                  message: "Member created and assigned successfully",
                  data: assignment_payload(@assignment),
                  status: :created
                )
              else
                render_error(errors: @assignment.errors.full_messages)
                raise ActiveRecord::Rollback
              end
            else
              render_error(errors: @user.errors.full_messages)
              raise ActiveRecord::Rollback
            end
          end
        rescue Pundit::NotAuthorizedError
          render_error(message: "You are not authorized to create members for this restaurant", status: :forbidden)
        end

        def available_users
          restaurant = Restaurant.find_by(public_id: params[:restaurant_id]) || Restaurant.find_by(id: params[:restaurant_id])

          if restaurant.nil?
            render_error(message: "Restaurant not found", status: :not_found)
            return
          end

          authorize restaurant, :create_member?, policy_class: ::Restaurants::RestaurantUserPolicy

          # Users with role member who are not in this restaurant
          scope = User.where(role: :member)
                      .where.not(id: restaurant.users.select(:id))

          if params[:q].present?
            scope = scope.where("name ILIKE :q OR email ILIKE :q OR phone_number ILIKE :q", q: "%#{params[:q]}%")
          end

          # Sorting
          scope = apply_sort(scope, permitted: %w[created_at updated_at name email])

          @users = scope.all

          render_success(
            data: @users.map { |u| { id: u.id, name: u.name, email: u.email, phone_number: u.phone_number, role: u.role } }
          )
        end

        def show
          authorize @assignment, policy_class: ::Restaurants::RestaurantUserPolicy
          render_success(data: assignment_payload(@assignment))
        end

        def create
          # Resolve restaurant from public_id or integer id — never trust raw FK from params
          raw_restaurant_id = params.dig(:restaurant_assignment, :restaurant_id)
          restaurant = Restaurant.find_by(public_id: raw_restaurant_id) ||
                       Restaurant.find_by(id: raw_restaurant_id)
          return render_error(message: "Restaurant not found", status: :not_found) unless restaurant

          # Resolve user by email (preferred) or user_id integer
          if params.dig(:restaurant_assignment, :email).present?
            user = User.find_by(email: params[:restaurant_assignment][:email])
            return render_error(message: "User not found", status: :not_found) unless user
          else
            user = User.find_by(id: params.dig(:restaurant_assignment, :user_id))
            return render_error(message: "User not found", status: :not_found) unless user
          end

          role = params.dig(:restaurant_assignment, :role).presence || :member

          @assignment = RestaurantUser.new(
            restaurant: restaurant,
            user: user,
            role: role
          )
          authorize @assignment, policy_class: ::Restaurants::RestaurantUserPolicy

          if @assignment.save
            render_success(data: assignment_payload(@assignment), status: :created)
          else
            render_error(errors: @assignment.errors.full_messages)
          end
        end

        def update
          authorize @assignment, policy_class: ::Restaurants::RestaurantUserPolicy
          if @assignment.update(assignment_params)
            render_success(data: assignment_payload(@assignment))
          else
            render_error(errors: @assignment.errors.full_messages)
          end
        end

        def destroy
          authorize @assignment, policy_class: ::Restaurants::RestaurantUserPolicy
          @assignment.destroy!
          render_success(message: "Assignment removed successfully")
        end

        private

        def set_assignment
          @assignment = RestaurantUser.find(params[:id])
        rescue ActiveRecord::RecordNotFound
          render_error(message: "Assignment not found", status: :not_found)
        end

        def assignment_params
          # brakeman:ignore:MassAssignment - :role is the only updatable field on RestaurantUser;
          # restaurant_id and user_id are resolved from route context in #create, not from params.
          params.require(:restaurant_assignment).permit(:role)
        end

        def member_user_params
          params.require(:user).permit(:email, :password, :password_confirmation, :name, :phone_number)
        end

        def assignment_payload(assignment)
          {
            id: assignment.id,
            restaurant_id: assignment.restaurant_id,
            user_id: assignment.user_id,
            role: assignment.role,
            created_at: assignment.created_at,
            updated_at: assignment.updated_at,
            user_details: {
              name: assignment.user.name,
              email: assignment.user.email
            },
            restaurant_details: {
              name: assignment.restaurant.name,
              slug: assignment.restaurant.slug
            }
          }
        end
      end
    end
  end
end
