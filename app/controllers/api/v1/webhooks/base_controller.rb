# frozen_string_literal: true

module Api
  module V1
    module Webhooks
      class BaseController < Api::V1::BaseController
        skip_before_action :authenticate_user!
        before_action :authenticate_webhook!

        private

        def authenticate_webhook!
          token = request.headers["Authorization"]&.split(" ")&.last
          @api_key = ApiKey.authenticate(token)

          if @api_key.nil? || @api_key.expired?
            render json: { error: "Invalid or expired API key" }, status: :unauthorized
            return
          end

          @current_api_user = @api_key.user
          @api_key.update_columns(last_used_at: Time.current)
          
          # Optional: Verify if the user has access to the restaurant if restaurant_public_id is present
          authorize_restaurant_access if params[:restaurant_public_id].present?
        end

        def authorize_restaurant_access
          @restaurant = @current_api_user.restaurants.find_by(public_id: params[:restaurant_public_id])
          
          unless @restaurant
            render json: { error: "You do not have access to this restaurant" }, status: :forbidden
          end
        end
      end
    end
  end
end
