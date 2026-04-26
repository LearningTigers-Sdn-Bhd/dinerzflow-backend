# frozen_string_literal: true

module Api
  module V2
    module Restaurants
      class RestaurantsController < Api::V2::BaseController
        before_action :set_restaurant, only: [ :show, :update, :destroy, :purge ]
        before_action :set_restaurants_by_ids, only: [ :bulk_lifecycle, :bulk_purge ]

        def index
          authorize Restaurant, policy_class: ::Restaurants::RestaurantPolicy

          scope = policy_scope(Restaurant, policy_scope_class: ::Restaurants::RestaurantPolicy::Scope)
                    .includes(:custom_labels, :enabled_restaurant_features, :restaurant_users)

          scope = scope.where("name ILIKE ?", "%#{params[:q]}%") if params[:q].present?
          scope = apply_lifecycle_filter(scope)
          scope = apply_sort(scope, permitted: %w[created_at updated_at name])

          @pagy, restaurants = pagy(scope, page: pagination_params[:page], limit: pagination_params[:per_page] || 10)

          render_success(
            data: serialize_restaurants(restaurants),
            meta: pagy_metadata(@pagy)
          )
        end

        def show
          authorize @restaurant, policy_class: ::Restaurants::RestaurantPolicy
          render_success(data: serialize_restaurant(@restaurant))
        end

        def create
          restaurant = Restaurant.new(restaurant_params)
          authorize restaurant, policy_class: ::Restaurants::RestaurantPolicy

          if restaurant.save
            restaurant.restaurant_users.create!(user: current_user, role: :owner)
            render_success(data: serialize_restaurant(reload_restaurant(restaurant)), status: :created)
          else
            render_error(errors: restaurant.errors)
          end
        end

        def update
          authorize @restaurant, policy_class: ::Restaurants::RestaurantPolicy

          if @restaurant.update(restaurant_params)
            render_success(data: serialize_restaurant(reload_restaurant(@restaurant)))
          else
            render_error(errors: @restaurant.errors)
          end
        end

        def destroy
          authorize @restaurant, policy_class: ::Restaurants::RestaurantPolicy

          archive_restaurant!(@restaurant)
          render_success(data: serialize_restaurant(reload_restaurant(@restaurant)))
        end

        def bulk_lifecycle
          lifecycle_state = params[:lifecycle_state].to_s
          return render_invalid_lifecycle_state if lifecycle_state.blank? || !%w[active archived].include?(lifecycle_state)

          Restaurant.transaction do
            @restaurants.each do |restaurant|
              authorize restaurant, lifecycle_state == "active" ? :restore? : :destroy?, policy_class: ::Restaurants::RestaurantPolicy
              lifecycle_state == "active" ? restore_restaurant!(restaurant) : archive_restaurant!(restaurant)
            end
          end

          render_success(data: serialize_restaurants(reload_restaurants(@restaurants)))
        end

        def purge
          authorize @restaurant, :force_delete?, policy_class: ::Restaurants::RestaurantPolicy
          @restaurant.destroy!

          render_success(data: { id: params[:id], purged: true })
        end

        def bulk_purge
          @restaurants.each do |restaurant|
            authorize restaurant, :force_delete?, policy_class: ::Restaurants::RestaurantPolicy
          end

          ids = @restaurants.map(&:public_id)

          Restaurant.transaction do
            @restaurants.each(&:destroy!)
          end

          render_success(data: ids.map { |id| { id: id, purged: true } })
        end

        private

        def set_restaurant
          @restaurant = Restaurant.includes(:custom_labels, :enabled_restaurant_features, :restaurant_users).find_by!(public_id: params[:id])
        end

        def set_restaurants_by_ids
          ids = Array(params[:ids]).compact_blank
          return render_error(message: "ids param is required", status: :unprocessable_content) if ids.blank?

          @restaurants = Restaurant.where(public_id: ids).includes(:custom_labels, :enabled_restaurant_features, :restaurant_users)
          missing_ids = ids - @restaurants.map(&:public_id)
          return if missing_ids.empty?

          render_error(
            errors: missing_ids.map { |id| { code: "not_found", field: "ids", message: "Restaurant not found: #{id}" } },
            status: :not_found
          )
        end

        def restaurant_params
          p = params.key?(:restaurant) ? params.require(:restaurant) : params
          p.permit(
            :name,
            :slug,
            :description,
            :timezone,
            :lifecycle_state,
            custom_labels_attributes: [ :id, :label, :_destroy ],
            restaurant_features_attributes: [ :id, :feature, :_destroy, config: {} ]
          )
        end

        def apply_lifecycle_filter(scope)
          case params[:lifecycle_state]
          when "archived"
            scope.where(lifecycle_state: :archived)
          when "all", nil, ""
            params[:lifecycle_state] == "all" ? scope : scope.where(lifecycle_state: :active)
          else
            scope.where(lifecycle_state: params[:lifecycle_state])
          end
        end

        def archive_restaurant!(restaurant)
          restaurant.archive!
          restaurant.discard! if restaurant.respond_to?(:discarded?) && !restaurant.discarded?
        end

        def restore_restaurant!(restaurant)
          restaurant.restore!
          restaurant.undiscard! if restaurant.respond_to?(:discarded?) && restaurant.discarded?
        end

        def render_invalid_lifecycle_state
          render_error(
            errors: [ { code: "invalid", field: "lifecycle_state", message: "lifecycle_state must be active or archived" } ],
            status: :unprocessable_content
          )
        end

        def serialize_restaurants(restaurants)
          Api::V2::Restaurants::RestaurantSerializer.new(restaurants).serializable_hash
        end

        def serialize_restaurant(restaurant)
          Api::V2::Restaurants::RestaurantSerializer.new(restaurant).serializable_hash
        end

        def reload_restaurant(restaurant)
          Restaurant.includes(:custom_labels, :enabled_restaurant_features, :restaurant_users).find(restaurant.id)
        end

        def reload_restaurants(restaurants)
          Restaurant.includes(:custom_labels, :enabled_restaurant_features, :restaurant_users).where(id: restaurants.map(&:id))
        end

      end
    end
  end
end
