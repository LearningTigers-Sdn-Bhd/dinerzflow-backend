# frozen_string_literal: true

module Api
  module V1
    module Apidocs
      class VoucherEndpointsController < BaseController
        # GET /api/v1/apidocs/restaurants/:restaurant_id/voucher_endpoints
        def index
          endpoints = ::VoucherEndpoints::Registry.all(base_url: request.base_url)
          render_success(data: endpoints)
        end

        # GET /api/v1/apidocs/restaurants/:restaurant_id/voucher_endpoints/:slug
        def show
          endpoint = ::VoucherEndpoints::Registry.find_by_slug(params[:id], base_url: request.base_url)

          if endpoint
            render_success(data: endpoint)
          else
            render_error(errors: [ "Endpoint not found" ], status: :not_found)
          end
        end
      end
    end
  end
end
