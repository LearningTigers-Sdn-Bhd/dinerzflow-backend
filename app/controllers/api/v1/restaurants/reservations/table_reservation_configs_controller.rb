# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Reservations
        class TableReservationConfigsController < BaseController
          before_action :set_restaurant
          before_action :set_feature

          # GET /api/v1/restaurants/:restaurant_id/reservations/table_reservation_config
          def show
            authorize @feature, policy_class: ::Restaurants::RestaurantFeaturePolicy
            render_success(data: @feature.config)
          end

          # PATCH/PUT /api/v1/restaurants/:restaurant_id/reservations/table_reservation_config
          def update
            authorize @feature, policy_class: ::Restaurants::RestaurantFeaturePolicy
            
            if @feature.update(config_params)
              render_success(data: @feature.config)
            else
              render_error(errors: @feature.errors.full_messages)
            end
          end

          private

          def set_restaurant
            @restaurant = Restaurant.find_by(public_id: params[:restaurant_id]) ||
                          Restaurant.find_by(slug: params[:restaurant_id]) ||
                          Restaurant.find_by(id: params[:restaurant_id])
            render_error(message: "Restaurant not found", status: :not_found) unless @restaurant
          end

          def set_feature
            # Find or initialize the table_reservation feature
            @feature = @restaurant.restaurant_features.find_or_initialize_by(feature: :table_reservation)
          end

          def config_params
            # For JSONB columns with deep nesting, we need to be more explicit 
            # or permit the nested structures.
            params.require(:table_reservation_config).permit(
              config: [
                :open_hour, 
                :close_hour, 
                period: [:breakfast, :lunch, :dinner],
                shift_boundaries: [:breakfast_end_hour, :lunch_start_hour, :lunch_end_hour, :dinner_start_hour, :dinner_end_hour]
              ]
            )
          end
        end
      end
    end
  end
end
