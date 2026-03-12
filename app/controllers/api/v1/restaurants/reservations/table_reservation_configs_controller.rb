# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Reservations
        class TableReservationConfigsController < BaseController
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

          def set_feature
            # Find or initialize the table_reservation feature
            @feature = @restaurant.restaurant_features.find_or_initialize_by(feature: :table_reservation)
          end

          def config_params
            # JSONB config column accepts arbitrary nested structure.
            # Using permit(config: {}) allows all keys at any depth while still
            # requiring the top-level :table_reservation_config and :config keys.
            params.require(:table_reservation_config).permit(config: {})
          end
        end
      end
    end
  end
end
