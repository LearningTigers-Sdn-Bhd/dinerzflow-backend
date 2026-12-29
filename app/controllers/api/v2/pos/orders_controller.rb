# frozen_string_literal: true

module Api
  module V2
    module Pos
      class OrdersController < BaseController
        before_action :set_order, except: [ :index, :create ]

        def index
          status = PosOrder.statuses.key?(params[:status]) ? params[:status] : "open"
          orders = @restaurant.pos_orders.where(status: status)
                              .includes(:customer, :customer_voucher, :pos_einvoice, :pos_order_lines, :pos_payments, table: :section)
          # The floor needs every open order. History is paginated.
          return render_success(data: OrderSerializer.new(orders.order(:id)).serializable_hash) if status == "open"

          render_paginated(orders.order(closed_at: :desc), each_serializer: OrderSerializer, limit: 20)
        end

        def show
          render_order
        end

        def create
          order = ::Pos::OrderService.create(
            restaurant: @restaurant, user: current_user, order_type: params[:order_type].presence || "dine_in",
            table: table_from_param, guests: params[:guests], note: params[:note]
          )
          render_success(data: OrderSerializer.new(order).serializable_hash, status: :created)
        end

        def update
          attributes = params.permit(:guests, :note).to_h
          attributes[:table] = table_from_param if params.key?(:table_id)
          service.update(attributes)
          render_order
        end

        def fire
          service.fire
          render_order
        end

        # Returns the new bill.
        def split
          selections = params.permit(lines: [ :id, :quantity ]).fetch(:lines, []).map(&:to_h)
          target = service.split(selections)
          render_success(data: OrderSerializer.new(target).serializable_hash, status: :created)
        end

        def discount
          if params[:voucher_code].present?
            service.apply_voucher(params[:voucher_code], line_id: params[:line_id])
          else
            service.apply_discount(type: params[:discount_type], value: params[:discount_value], reason: params[:reason])
          end
          render_order
        end

        def remove_discount
          service.remove_discount
          render_order
        end

        def void
          service.void(reason: params[:reason], restock: ActiveModel::Type::Boolean.new.cast(params[:restock]) || false)
          render_order
        end

        def pay
          service.pay(
            payment_method: params[:payment_method], amount: params[:amount], tendered: params[:tendered],
            reference: params[:reference], tip: params[:tip], register_id: params[:register_id],
            idempotency_key: params[:idempotency_key]
          )
          render_order
        end

        def refund
          service.refund(
            payment_id: params[:payment_id], amount: params[:amount], reason: params[:reason],
            register_id: params[:register_id], idempotency_key: params[:idempotency_key]
          )
          render_order
        end

        private

        def set_order
          @order = @restaurant.pos_orders.find_by!(public_id: params[:id])
        end

        def service
          @service ||= ::Pos::OrderService.new(@order, user: current_user, manager: manager?)
        end

        def render_order
          render_success(data: OrderSerializer.new(@order).serializable_hash)
        end

        def table_from_param
          return if params[:table_id].blank?

          Table.joins(:section).where(sections: { restaurant_id: @restaurant.id }).find(params[:table_id])
        end
      end
    end
  end
end
