# frozen_string_literal: true

module Api
  module V1
    module Webhooks
      class BaseController < Api::V1::BaseController
        auth_mode :api_key_only
        before_action :authorize_restaurant_access_if_present

        private

        def authorize_restaurant_access_if_present
          return unless params[:restaurant_public_id].present?

          authorize_restaurant_access
        end

        def authorize_restaurant_access
          @restaurant = if current_user.super_admin? || current_user.admin?
                          Restaurant.find_by(public_id: params[:restaurant_public_id])
                        else
                          current_user.restaurants.find_by(public_id: params[:restaurant_public_id])
                        end

          unless @restaurant
            render_error(message: "You do not have access to this restaurant", status: :forbidden)
          end
        end
      end
    end
  end
end
