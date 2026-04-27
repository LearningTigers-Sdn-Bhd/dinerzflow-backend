# frozen_string_literal: true

module Api
  module V2
    module Vouchers
      class AnalyticsController < BaseController
        def index
          vouchers_scope = authorized_vouchers_scope

          if params[:restaurant_id].present?
            restaurant = Restaurant.find_by(public_id: params[:restaurant_id])
            return render_error(message: "Restaurant not found.", status: :not_found) if restaurant.nil?

            vouchers_scope = vouchers_scope.where(restaurant_id: restaurant.id)
            return render_error(message: "Restaurant not found.", status: :not_found) if vouchers_scope.none?
          end

          analytics = with_effective_time_zone do
            ::Vouchers::AnalyticsService.new(nil, period: trend_period, start_date: trend_start_date, vouchers_scope: vouchers_scope).call
          end

          render_success(data: analytics)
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

        def with_effective_time_zone(&block)
          zone = current_restaurant&.timezone.presence || "Asia/Kuala_Lumpur"
          Time.use_zone(zone, &block)
        end
      end
    end
  end
end
