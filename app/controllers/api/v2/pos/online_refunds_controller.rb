# frozen_string_literal: true

module Api
  module V2
    module Pos
      # Refunds that did not reach the customer, or that Curlec does not confirm.
      class OnlineRefundsController < BaseController
        before_action :authorize_manager!

        def index
          render_success(data: @restaurant.pos_online_refunds.needs_staff.includes(:pos_order).order(:id).map { |refund| payload(refund) })
        end

        def handled
          refund = @restaurant.pos_online_refunds.find_by!(public_id: params[:id])
          ::Pos::OnlineRefundService.new(@restaurant).resolve(
            refund, user: current_user, reason: params[:reason], payment_method: params[:payment_method], register_id: params[:register_id]
          )
          render_success(data: payload(refund))
        end

        private

        def payload(refund)
          {
            id: refund.public_id, status: refund.status, amount: refund.amount, error: refund.error,
            gateway_refund_id: refund.gateway_refund_id, order_number: refund.pos_order.number, created_at: refund.created_at.iso8601
          }
        end
      end
    end
  end
end
