# frozen_string_literal: true

module Api
  module V1
    class VouchersController < BaseController
      auth_mode :jwt_or_api_key

      def verify
        query = params[:query].to_s.strip
        return render_error(message: "query is required", status: :bad_request) if query.blank?

        result = redemption_service.verify(identifier: query)

        if result[:success]
          render_success(data: result[:data])
        else
          render_error(message: "Voucher not found.", status: :not_found)
        end
      end

      def redeem
        identifier = params[:public_id].presence || params[:code].presence
        return render_error(message: "code or public_id is required", status: :unprocessable_content) if identifier.blank?

        result = redemption_service.redeem(
          identifier: identifier,
          redeemer_id: current_user.id,
          original_amount: params[:original_price],
          final_amount: params[:final_price],
          discounted_amount: params[:discounted_price]
        )

        if result[:success]
          render_success(message: result[:message])
        elsif result[:message] == "Voucher not found."
          render_error(message: result[:message], status: :not_found)
        else
          render_error(message: result[:message], status: :unprocessable_content)
        end
      end

      def analytics
        scoped_vouchers = authorized_vouchers_scope

        if params[:restaurant_id].present?
          scoped_vouchers = scoped_vouchers.joins(:restaurant).where(restaurants: { public_id: params[:restaurant_id] })
          return render_error(message: "Restaurant not found.", status: :not_found) if scoped_vouchers.none?
        end

        analytics_data = with_effective_time_zone do
          ::Vouchers::AnalyticsService.new(
            vouchers_scope: scoped_vouchers,
            period: trend_period,
            start_date: trend_start_date
          ).call
        end

        render_success(data: analytics_data)
      end

      private

      def authorized_vouchers_scope
        policy_scope(Voucher, policy_scope_class: ::Restaurants::VoucherPolicy::Scope)
      end

      def redemption_service
        @redemption_service ||= ::Vouchers::RedemptionService.new(
          authorized_restaurant_ids: authorized_vouchers_scope.select(:restaurant_id).distinct
        )
      end

      def trend_period
        raw = params[:period].to_i
        ::Vouchers::AnalyticsService::VALID_PERIODS.include?(raw) ? raw : 7
      end

      def trend_start_date
        Date.parse(params[:start_date].to_s)
      rescue ArgumentError, TypeError
        Time.zone.today
      end

      def effective_time_zone
        tz = current_user.respond_to?(:timezone) ? current_user.timezone : nil
        tz.presence || "Asia/Kuala_Lumpur"
      end

      def with_effective_time_zone(&block)
        Time.use_zone(effective_time_zone, &block)
      end
    end
  end
end
