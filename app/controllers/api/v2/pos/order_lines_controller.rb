# frozen_string_literal: true

module Api
  module V2
    module Pos
      class OrderLinesController < BaseController
        before_action :set_order

        # Without item_id it is an open item: a name and a price that are not on the menu.
        def create
          if params[:item_id].blank?
            service.add_open_line(name: params[:name], price: params[:price], quantity: params[:quantity] || 1, note: params[:note],
                                  idempotency_key: params[:idempotency_key])
            return render_order(status: :created)
          end

          service.add_line(
            item: @restaurant.pos_items.find(params[:item_id]),
            quantity: params[:quantity] || 1,
            modifiers: params.permit(modifiers: [ :group, :option ]).fetch(:modifiers, []).map(&:to_h),
            note: params[:note],
            idempotency_key: params[:idempotency_key]
          )
          render_order(status: :created)
        end

        def update
          service.update_line(params[:id], params.permit(:quantity, :note))
          render_order
        end

        def destroy
          service.remove_line(params[:id], reason: params[:reason], restock: restock?)
          render_order
        end

        private

        def restock?
          ActiveModel::Type::Boolean.new.cast(params[:restock]) || false
        end

        def set_order
          @order = @restaurant.pos_orders.find_by!(public_id: params[:order_id])
        end

        def service
          ::Pos::OrderService.new(@order, user: current_user, manager: manager?)
        end

        def render_order(status: :ok)
          render_success(data: OrderSerializer.new(@order).serializable_hash, status: status)
        end
      end
    end
  end
end
