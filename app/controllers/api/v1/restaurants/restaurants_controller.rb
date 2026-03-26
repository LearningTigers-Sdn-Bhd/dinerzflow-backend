# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      class RestaurantsController < BaseController
        before_action :set_restaurant, only: [ :show, :update, :destroy, :restore, :force_delete, :show_custom_labels ]
        before_action :set_restaurants_by_ids, only: [ :bulk_archive, :bulk_restore, :bulk_force_delete ]

        def index
          authorize Restaurant, policy_class: ::Restaurants::RestaurantPolicy

          # Use Policy Scope
          scope = policy_scope(Restaurant, policy_scope_class: ::Restaurants::RestaurantPolicy::Scope)

          # Filtering
          scope = scope.where("name ILIKE ?", "%#{params[:q]}%") if params[:q].present?

          # Visibility Filter
          if params[:status] == "archived"
            scope = scope.discarded
          elsif params[:status] == "all"
            # no filter — include both kept and discarded
          else
            scope = scope.kept
          end

          # Activity Filter
          if params[:active_status] == "active"
            scope = scope.where(active_status: true)
          elsif params[:active_status] == "inactive"
            scope = scope.where(active_status: false)
          end

          # Sorting
          scope = apply_sort(scope, permitted: %w[created_at updated_at name])

          # Eager-load restaurant_users and restaurant_features to avoid N+1 in restaurant_payload
          scope = scope.includes(:restaurant_users, :restaurant_features)

          # Pagination
          @pagy, @restaurants = pagy(scope, limit: params[:per_page] || 10)

          render_success(
            data: @restaurants.map { |r| restaurant_payload(r, include_labels: false) },
            meta: pagy_metadata(@pagy)
          )
        end

        def show
          authorize @restaurant, policy_class: ::Restaurants::RestaurantPolicy
          render_success(data: restaurant_payload(@restaurant, include_labels: true, include_overview: true))
        end

        def create
          @restaurant = Restaurant.new(restaurant_params)
          authorize @restaurant, policy_class: ::Restaurants::RestaurantPolicy

          if @restaurant.save
            # Automatically assign the creator as owner
            @restaurant.restaurant_users.create(user: current_user, role: :owner)
            render_success(data: restaurant_payload(@restaurant, include_labels: true, include_overview: true), status: :created)
          else
            render_error(errors: @restaurant.errors.full_messages)
          end
        end

        def update
          authorize @restaurant, policy_class: ::Restaurants::RestaurantPolicy
          if @restaurant.update(restaurant_params)
            render_success(data: restaurant_payload(@restaurant, include_labels: true, include_overview: true))
          else
            render_error(errors: @restaurant.errors.full_messages)
          end
        end

        def show_custom_labels
          authorize @restaurant, :show?, policy_class: ::Restaurants::RestaurantPolicy

          render_success(
            data: @restaurant.custom_labels.map do |cl|
              {
                id: cl.id,
                label: cl.label,
                payload: cl.payload,
                created_at: cl.created_at,
                updated_at: cl.updated_at
              }
            end
          )
        end

        def destroy
          authorize @restaurant, policy_class: ::Restaurants::RestaurantPolicy
          if @restaurant.discard
            render_success(message: "Restaurant archived successfully")
          else
            render_error(errors: @restaurant.errors.full_messages)
          end
        end

        def restore
          authorize @restaurant, policy_class: ::Restaurants::RestaurantPolicy
          if @restaurant.undiscard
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

        def bulk_archive
          @restaurants.each { |r| authorize r, policy_class: ::Restaurants::RestaurantPolicy }
          Restaurant.transaction do
            @restaurants.each(&:discard!)
          end
          render_success(message: "#{@restaurants.size} restaurant(s) archived successfully")
        rescue ActiveRecord::RecordInvalid => e
          render_error(errors: [ e.message ])
        end

        def bulk_restore
          @restaurants.each { |r| authorize r, :restore?, policy_class: ::Restaurants::RestaurantPolicy }
          Restaurant.transaction do
            @restaurants.each(&:undiscard!)
          end
          render_success(message: "#{@restaurants.size} restaurant(s) restored successfully")
        rescue ActiveRecord::RecordInvalid => e
          render_error(errors: [ e.message ])
        end

        def bulk_force_delete
          @restaurants.each { |r| authorize r, :force_delete?, policy_class: ::Restaurants::RestaurantPolicy }
          Restaurant.transaction do
            @restaurants.each(&:destroy!)
          end
          render_success(message: "#{@restaurants.size} restaurant(s) permanently deleted")
        end

        private

        def set_restaurant
          # Support lookup by public_id or slug or id
          @restaurant = Restaurant.find_by(public_id: params[:id]) ||
                        Restaurant.find_by(slug: params[:id]) ||
                        Restaurant.find_by(id: params[:id])

          render_error(message: "Restaurant not found", status: :not_found) unless @restaurant
        end

        def set_restaurants_by_ids
          ids = Array(params[:ids])
          if ids.blank?
            render_error(message: "ids param is required", status: :unprocessable_content)
            return
          end
          @restaurants = Restaurant.where(public_id: ids)
          missing = ids - @restaurants.map(&:public_id)
          if missing.any?
            render_error(message: "Restaurants not found: #{missing.join(', ')}", status: :not_found) and return
          end
        end

        def restaurant_params
          params.require(:restaurant).permit(
            :name, :slug, :description, :active_status, :webhook_url,
            custom_labels_attributes: [ :id, :label, :_destroy ],
            restaurant_features_attributes: [ :id, :feature, :_destroy, config: {} ]
          )
        end

        def restaurant_payload(restaurant, include_labels: true, include_overview: false)
          # Determine the user's role in the context of this restaurant
          role = if current_user.super_admin?
                   "super_admin"
          elsif current_user.admin?
                   "admin"
          else
                   # Look up the specific assignment for this restaurant
                   assignment = restaurant.restaurant_users.find_by(user_id: current_user.id)
                   "restaurant_#{assignment.role}" if assignment
          end

          payload = {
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
            current_user_role: role,
            features: restaurant.restaurant_features.map { |f| { id: f.id, feature: f.feature, config: f.config } }
          }

          if include_labels
            payload[:custom_labels] = restaurant.custom_labels.map do |cl|
              {
                id: cl.id,
                label: cl.label,
                payload: cl.payload,
                created_at: cl.created_at,
                updated_at: cl.updated_at
              }
            end
          end

          if include_overview
            payload[:overview] = ::Restaurants::OverviewService.new(restaurant).call
          end

          payload
        end
      end
    end
  end
end
