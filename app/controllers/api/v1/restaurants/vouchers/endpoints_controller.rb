# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Vouchers
        class EndpointsController < Api::V1::BaseController
          before_action :set_restaurant

          # GET /api/v1/restaurants/:restaurant_id/vouchers/endpoints
          def index
            authorize @restaurant, policy_class: ::Restaurants::VoucherEndpointPolicy
            endpoints = ::VoucherEndpoints::Registry.all(base_url: request.base_url)
            render_success(data: endpoints)
          end

          # GET /api/v1/restaurants/:restaurant_id/vouchers/endpoints/:slug
          def show
            authorize @restaurant, policy_class: ::Restaurants::VoucherEndpointPolicy
            endpoint = ::VoucherEndpoints::Registry.find_by_slug(params[:slug], base_url: request.base_url)

            if endpoint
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
end
