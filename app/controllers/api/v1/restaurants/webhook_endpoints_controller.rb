module Api
  module V1
    module Restaurants
      class WebhookEndpointsController < Api::V1::BaseController
        before_action :set_restaurant

        # GET /api/v1/restaurants/:restaurant_id/webhook_endpoints
        def index
          authorize @restaurant, policy_class: ::Restaurants::WebhookEndpointPolicy
          endpoints = ::Webhooks::Registry.all(restaurant: @restaurant, base_url: request.base_url)
          render_success(data: endpoints)
        end

        # GET /api/v1/restaurants/:restaurant_id/webhook_endpoints/:slug
        def show
          authorize @restaurant, policy_class: ::Restaurants::WebhookEndpointPolicy
          endpoint = ::Webhooks::Registry.find_by_slug(params[:slug], restaurant: @restaurant, base_url: request.base_url)

          if endpoint
            # Inject dynamic context if required by the endpoint definition
            context = ::Webhooks::ContextProvider.call(endpoint[:context_key], @restaurant)
            endpoint[:context] = context if context

            render_success(data: endpoint)
          else
            render_error(errors: [ "Endpoint not found" ], status: :not_found)
          end
        end

        private

        def set_restaurant
          @restaurant = Restaurant.kept.find_by!(public_id: params[:restaurant_id])
        end
      end
    end
  end
end
