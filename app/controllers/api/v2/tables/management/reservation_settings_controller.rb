# frozen_string_literal: true

module Api
  module V2
    module Tables
      module Management
        class ReservationSettingsController < Api::V2::Tables::BaseController
          before_action :set_feature

          def show
            authorize @feature, policy_class: ::Restaurants::RestaurantFeaturePolicy
            render_success(data: @feature.config)
          end

          def update
            authorize @feature, policy_class: ::Restaurants::RestaurantFeaturePolicy

            if @feature.update(config_params)
              render_success(data: @feature.config)
            else
              render_error(errors: @feature.errors)
            end
          end

          private

          def set_feature
            require_restaurant!
            return if performed?

            @feature = @restaurant.restaurant_features.find_or_initialize_by(feature: :table_reservation)
          end

          def config_params
            p = params.key?(:reservation_setting) ? params.require(:reservation_setting) : params
            p.permit(config: {})
          end
        end
      end
    end
  end
end
