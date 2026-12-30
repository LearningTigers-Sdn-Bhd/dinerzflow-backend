# frozen_string_literal: true

module Api
  module V2
    module Pos
      class PurchaseOrdersController < BaseController
        before_action :authorize_manager!
        before_action :set_purchase, only: [ :receive, :cancel ]

        # Latest first. shortcut: the last 100 only, add paging when a restaurant needs older ones.
        def index
          purchases = @restaurant.pos_purchase_orders.includes(:pos_supplier, :user, :pos_purchase_order_lines).order(id: :desc).limit(100)
          render_success(data: purchases.map { |purchase| payload(purchase) })
        end

        def create
          purchase = service.order(
            supplier: @restaurant.pos_suppliers.find(params[:supplier_id]), note: params[:note],
            lines: params.permit(lines: [ :ingredient_id, :quantity, :total_cost ]).to_h.fetch(:lines, [])
          )
          render_success(data: payload(purchase), status: :created)
        end

        def receive
          quantities = params.permit(lines: [ :id, :quantity ]).to_h.fetch(:lines, [])
          service.receive(@purchase, quantities: quantities.to_h { |line| [ line["id"].to_s, line["quantity"] ] })
          render_success(data: payload(@purchase.reload))
        end

        def cancel
          render_success(data: payload(service.cancel(@purchase)))
        end

        private

        def set_purchase
          @purchase = @restaurant.pos_purchase_orders.find(params[:id])
        end

        def service
          ::Pos::PurchaseService.new(@restaurant, user: current_user)
        end

        def payload(purchase)
          lines = purchase.pos_purchase_order_lines.sort_by(&:id)
          {
            id: purchase.id, status: purchase.status, note: purchase.note, supplier: purchase.pos_supplier.slice(:id, :name, :phone, :email),
            user: purchase.user&.name, total: lines.sum(BigDecimal("0"), &:total_cost),
            created_at: purchase.created_at.iso8601, received_at: purchase.received_at&.iso8601,
            lines: lines.map { |line| line.slice(:id, :name, :unit, :quantity, :received_quantity, :total_cost) }
          }
        end
      end
    end
  end
end
