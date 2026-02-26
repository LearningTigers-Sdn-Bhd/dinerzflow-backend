module Api
  module V1
    module Restaurants
      class RestaurantsController < BaseController
        before_action :set_restaurant, only: [:show, :update, :destroy, :restore, :force_delete]

        def index
          authorize Restaurant, policy_class: ::Restaurants::RestaurantPolicy
          
          # Use Policy Scope
          scope = policy_scope(Restaurant, policy_scope_class: ::Restaurants::RestaurantPolicy::Scope)
          
          # Filtering
          scope = scope.where("name ILIKE ?", "%#{params[:q]}%") if params[:q].present?
          
          # Visibility Filter
          if params[:status] == 'archived'
            scope = scope.where.not(deleted_at: nil)
          elsif params[:status] == 'all'
            # No filter on deleted_at
          else
            scope = scope.where(deleted_at: nil)
          end

          # Activity Filter
          if params[:active_status] == 'active'
            scope = scope.where(active_status: true)
          elsif params[:active_status] == 'inactive'
            scope = scope.where(active_status: false)
          end

          # Sorting
          sort_by = params[:sort_by] || 'created_at'
          sort_order = params[:sort_order] || 'desc'
          scope = scope.order(sort_by => sort_order)

          # Pagination
          @pagy, @restaurants = pagy(scope, limit: params[:per_page] || 10)
          
          render_success(
            data: @restaurants.map { |r| restaurant_payload(r) },
            meta: pagy_metadata(@pagy)
          )
        end

        def show
          authorize @restaurant, policy_class: ::Restaurants::RestaurantPolicy
          render_success(data: restaurant_payload(@restaurant))
        end

        def create
          @restaurant = Restaurant.new(restaurant_params)
          authorize @restaurant, policy_class: ::Restaurants::RestaurantPolicy
          
          if @restaurant.save
            # Automatically assign the creator as owner
            @restaurant.restaurant_users.create(user: current_user, role: :owner)
            render_success(data: restaurant_payload(@restaurant), status: :created)
          else
            render_error(errors: @restaurant.errors.full_messages)
          end
        end

        def update
          authorize @restaurant, policy_class: ::Restaurants::RestaurantPolicy
          if @restaurant.update(restaurant_params)
            render_success(data: restaurant_payload(@restaurant))
          else
            render_error(errors: @restaurant.errors.full_messages)
          end
        end

        def destroy
          authorize @restaurant, policy_class: ::Restaurants::RestaurantPolicy
          if @restaurant.update(deleted_at: Time.current)
            render_success(message: "Restaurant archived successfully")
          else
            render_error(errors: @restaurant.errors.full_messages)
          end
        end

        def restore
          authorize @restaurant, policy_class: ::Restaurants::RestaurantPolicy
          if @restaurant.update(deleted_at: nil)
            render_success(message: "Restaurant restored successfully", data: restaurant_payload(@restaurant))
          else
            render_error(errors: @restaurant.errors.full_messages)
          end
        end

        def force_delete
          authorize @restaurant, policy_class: ::Restaurants::RestaurantPolicy
          @restaurant.destroy!
          render_success(message: "Restaurant permanently deleted")
        end

        private

        def set_restaurant
          # Support lookup by public_id or slug or id
          @restaurant = Restaurant.find_by(public_id: params[:id]) ||
                        Restaurant.find_by(slug: params[:id]) ||
                        Restaurant.find_by(id: params[:id])

          render_error(message: "Restaurant not found", status: :not_found) unless @restaurant
        end

        def restaurant_params
          params.require(:restaurant).permit(:name, :slug, :description, :active_status, :webhook_url)
        end

        def restaurant_payload(restaurant)
          # Determine the user's role in the context of this restaurant
          role = if current_user.super_admin?
                   'super_admin'
                 elsif current_user.admin?
                   'admin'
                 else
                   # Look up the specific assignment for this restaurant
                   assignment = restaurant.restaurant_users.find_by(user_id: current_user.id)
                   "restaurant_#{assignment.role}" if assignment
                 end

          {
            id: restaurant.id,
            public_id: restaurant.public_id,
            slug: restaurant.slug,
            name: restaurant.name,
            description: restaurant.description,
            active_status: restaurant.active_status,
            payment_status: restaurant.payment_status,
            webhook_url: restaurant.webhook_url,
            deleted_at: restaurant.deleted_at,
            created_at: restaurant.created_at,
            updated_at: restaurant.updated_at,
            current_user_role: role
          }
        end
      end
    end
  end
end
