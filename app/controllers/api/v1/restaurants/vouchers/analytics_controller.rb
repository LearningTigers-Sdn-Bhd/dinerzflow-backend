# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Vouchers
        class AnalyticsController < BaseController
          auth_mode :jwt_or_api_key
          before_action :set_restaurant

          def index
            authorize Voucher, :analytics?, policy_class: ::Restaurants::VoucherPolicy

            analytics_data = ::Vouchers::AnalyticsService.new(
              @restaurant,
              period: trend_period,
              start_date: trend_start_date
            ).call
            render_success(data: analytics_data)
          end

          private

          def trend_period
            raw = params[:period].to_i
            ::Vouchers::AnalyticsService::VALID_PERIODS.include?(raw) ? raw : 7
          end

          def trend_start_date
            Date.parse(params[:start_date].to_s)
          rescue ArgumentError, TypeError
            Time.zone.today
          end

          def set_restaurant
            @restaurant = Restaurant.find_by(public_id: params[:restaurant_id]) ||
                          Restaurant.find_by(id: params[:restaurant_id])

            render_error(message: "Restaurant not found", status: :not_found) unless @restaurant
          end
        end
      end
    end
  end
end
