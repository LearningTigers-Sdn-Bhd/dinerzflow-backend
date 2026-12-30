# frozen_string_literal: true

module Api
  module V2
    module Pos
      class OfflineSalesController < BaseController
        def create
          order = ::Pos::OfflineSaleService.new(@restaurant, user: current_user).call(sale_params)
          render_success(data: OrderSerializer.new(order).serializable_hash, status: :created)
        end

        private

        def sale_params
          params.permit(
            :id, :receipt, :sold_at, :order_type, :note, :register_id, :service_charge_rate, :tax_rate, :total,
            :payment_method, :tendered, :rounding, :sold_by, :shift_id,
            lines: [ :item_id, :name, :quantity, :unit_price, :note, { modifiers: [ :group, :option, :price ] } ]
          ).to_h
        end
      end
    end
  end
end
