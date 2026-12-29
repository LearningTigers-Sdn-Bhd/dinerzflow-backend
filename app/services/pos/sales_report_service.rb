# frozen_string_literal: true

module Pos
  # Sales count on the day the bill was settled. Money counts on the day it moved.
  class SalesReportService
    TOP_ITEMS = 10

    def initialize(restaurant:, range:)
      @restaurant = restaurant
      @range = range
    end

    def call
      orders = @restaurant.pos_orders.paid.where(closed_at: @range)
      voids = PosOrderLine.voided.joins(:pos_order).where(pos_orders: { restaurant_id: @restaurant.id }, updated_at: @range)
      sold = PosOrderLine.where(pos_order_id: orders.select(:id)).where.not(status: :voided)
      cost = sold.sum("unit_cost * quantity").round(2)
      total = orders.sum(:total)
      count = orders.count

      {
        orders_count: count,
        guests: orders.sum(:guests),
        subtotal: orders.sum(:subtotal),
        discounts: orders.sum(:discount_amount),
        service_charge: orders.sum(:service_charge_amount),
        tax: orders.sum(:tax_amount),
        total: total,
        average_order: count.zero? ? BigDecimal("0") : (total / count).round(2),
        refunds: movements.refunds.sum(:amount),
        tips: movements.payments.sum(:tip),
        food_cost: cost,
        gross_profit: orders.sum(:subtotal) - orders.sum(:discount_amount) - cost,
        voided_items_count: voids.sum(:quantity),
        voided_items_value: voids.sum("unit_price * quantity"),
        payment_methods: payment_methods,
        top_items: top_items(sold)
      }
    end

    private

    def movements
      PosPayment.joins(:pos_order).where(pos_orders: { restaurant_id: @restaurant.id }, created_at: @range)
    end

    def payment_methods
      taken = movements.payments.group(:payment_method).sum("pos_payments.amount + pos_payments.rounding + pos_payments.tip")
      refunded = movements.refunds.group(:payment_method).sum("pos_payments.amount + pos_payments.rounding")

      PosPayment.payment_methods.keys.map do |method|
        received = taken.fetch(method, BigDecimal("0"))
        returned = refunded.fetch(method, BigDecimal("0"))
        { payment_method: method, received: received, refunded: returned, net: received - returned }
      end
    end

    def top_items(sold)
      sold.group(:name)
        .order(Arel.sql("SUM(quantity) DESC, name"))
        .limit(TOP_ITEMS)
        .pluck(:name, Arel.sql("SUM(quantity)"), Arel.sql("SUM(unit_price * quantity)"))
        .map { |name, quantity, sales| { name: name, quantity: quantity.to_i, sales: sales } }
    end
  end
end
