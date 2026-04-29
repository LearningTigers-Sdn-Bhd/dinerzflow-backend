# frozen_string_literal: true

module Api
  module V2
    module PosIntegrations
      class ConfigsController < BaseController
        def show
          authorize @restaurant, :show?, policy_class: ::Restaurants::RestaurantPolicy

          is_connected = @pos_feature.config.present? && ::PosIntegrations::MainService.new(@pos_feature).ping

          render_success(data: {
            brand_name: @pos_feature.config&.dig("brand_name"),
            is_connected: is_connected,
            updated_at: @pos_feature.updated_at,
            webhook_id: @pos_feature.config&.dig("webhook_id"),
            webhooks: @pos_feature.config&.dig("webhooks")
          })
        end

        def update
          authorize @restaurant, :update?, policy_class: ::Restaurants::RestaurantPolicy

          updated_config = (@pos_feature.config || {}).merge(config_params.to_h)
          temp_feature = @pos_feature.dup
          temp_feature.config = updated_config

          if ::PosIntegrations::MainService.new(temp_feature).ping
            if @pos_feature.update(config: updated_config)
              render_success(data: {
                brand_name: @pos_feature.config["brand_name"],
                is_connected: true,
                updated_at: @pos_feature.updated_at,
                webhook_id: @pos_feature.config["webhook_id"],
                webhooks: @pos_feature.config["webhooks"]
              })
            else
              render_error(errors: @pos_feature.errors)
            end
          else
            render_error(
              message: "Connection failed. Please check your access token and try again.",
              status: :unprocessable_content
            )
          end
        end

        private

        def config_params
          params.require(:config).permit(:brand_name, :access_token)
        end
      end
    end
  end
end
