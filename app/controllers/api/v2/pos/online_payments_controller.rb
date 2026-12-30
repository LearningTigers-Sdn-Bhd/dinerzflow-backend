# frozen_string_literal: true

module Api
  module V2
    module Pos
      class OnlinePaymentsController < BaseController
        before_action :authorize_manager!, only: [ :index, :retry, :handled ]
        before_action :set_online, only: [ :show, :destroy, :retry, :handled ]

        # Money that arrived and is on no bill.
        def index
          unapplied = @restaurant.pos_online_payments.unapplied.includes(:pos_order).order(:id)
          render_success(data: unapplied.map { |online| payload(online) })
        end

        def create
          order = @restaurant.pos_orders.find_by!(public_id: params[:order_id])
          online = service.start(order, amount: params[:amount], user: current_user, register_id: params[:register_id])
          render_success(data: payload(online), status: :created)
        end

        # The till asks this every few seconds while the customer pays.
        def show
          service.refresh(@online)
          render_success(data: payload(@online))
        end

        def destroy
          service.cancel(@online)
          render_success(data: payload(@online))
        end

        def retry
          service.retry_unapplied(@online)
          render_success(data: payload(@online))
        end

        # Staff gave the money back in the Curlec dashboard. The reason says how, for whoever checks it later.
        def handled
          @online.with_lock do
            raise ::Pos::Error, "This payment is already #{@online.status}." unless @online.unapplied?

            PosAuditLog.resolve!(@online, user: current_user, reason: params[:reason], detail: "Payment #{@online.gateway_payment_id}")
            @online.handled!
          end
          render_success(data: payload(@online))
        end

        private

        def set_online
          @online = @restaurant.pos_online_payments.find_by!(public_id: params[:id])
        end

        def service
          @service ||= ::Pos::OnlinePaymentService.new(@restaurant)
        end

        def payload(online)
          order = online.pos_order
          {
            id: online.public_id, status: online.status, amount: online.amount, url: online.url, error: online.error,
            gateway_payment_id: online.gateway_payment_id, order_number: order.number, created_at: online.created_at.iso8601,
            order: (OrderSerializer.new(order.reload).serializable_hash if online.paid?)
          }
        end
      end
    end
  end
end
