# frozen_string_literal: true

module Pos
  # Sales count on the day the bill was settled. Money counts on the day it moved.
  class SalesReportService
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
        items: items(sold),
        days: by_time(orders, "YYYY-MM-DD"),
        hours: by_time(orders, "HH24"),
        staff: staff(orders),
        actions: actions
      }
    end

    private

    # shortcut: the newest rows only, page through them once a restaurant needs more in one report.
    def actions
      @restaurant.pos_audit_logs.where(created_at: @range).includes(:user, :pos_order).order(id: :desc).limit(500).map do |entry|
        entry.slice(:id, :action, :detail, :amount, :reason).merge(
          user: entry.user.name, order_number: entry.pos_order.number, created_at: entry.created_at.iso8601
        )
      end
    end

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

    def items(sold)
      sold.group(:name)
        .order(Arel.sql("SUM(quantity) DESC, name"))
        .pluck(:name, Arel.sql("SUM(quantity)"), Arel.sql("SUM(unit_price * quantity)"), Arel.sql("SUM(unit_cost * quantity)"))
        .map { |name, quantity, sales, cost| { name: name, quantity: quantity.to_i, sales: sales, food_cost: cost.round(2) } }
    end

    # Only periods with sales, in the time zone of the restaurant.
    def by_time(orders, format)
      local = PosOrder.sanitize_sql_array(
        [ "to_char(closed_at AT TIME ZONE 'UTC' AT TIME ZONE ?, ?)", Time.zone.tzinfo.name, format ]
      )
      orders.group(Arel.sql(local)).order(Arel.sql(local))
        .pluck(Arel.sql(local), Arel.sql("COUNT(*)"), Arel.sql("SUM(guests)"), Arel.sql("SUM(total)"))
        .map { |period, count, guests, total| { period: period, orders_count: count, guests: guests.to_i, total: total } }
    end

    # By who opened the bill. Diners who order by QR code have no name.
    def staff(orders)
      orders.left_joins(:opened_by).group("users.id", "users.name").order(Arel.sql("SUM(total) DESC"))
        .pluck("users.name", Arel.sql("COUNT(*)"), Arel.sql("SUM(discount_amount)"), Arel.sql("SUM(total)"))
        .map { |name, count, discounts, total| { name: name, orders_count: count, discounts: discounts, total: total } }
    end
  end
end
