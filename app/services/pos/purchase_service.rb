# frozen_string_literal: true

module Pos
  class PurchaseService
    MAX_LINES = 200

    def initialize(restaurant, user:)
      @restaurant = restaurant
      @user = user
    end

    # lines: [ { ingredient_id, quantity, total_cost } ]
    def order(supplier:, lines:, note: nil)
      raise Error, "Add at least one ingredient." if lines.blank?
      raise Error, "Order at most #{MAX_LINES} ingredients at a time." if lines.size > MAX_LINES
      raise Error, "List each ingredient once." if lines.uniq { |line| line["ingredient_id"].to_i }.size != lines.size

      PosPurchaseOrder.transaction do
        purchase = @restaurant.pos_purchase_orders.create!(pos_supplier: supplier, user: @user, note: note.presence)
        lines.each do |line|
          ingredient = @restaurant.pos_ingredients.find(line["ingredient_id"])
          purchase.pos_purchase_order_lines.create!(
            pos_ingredient: ingredient, name: ingredient.name, unit: ingredient.unit,
            quantity: line["quantity"], total_cost: line["total_cost"].presence || 0
          )
        end
        purchase
      end
    end

    # quantities: { line id => what really arrived }. A line that is not in it arrived in full.
    def receive(purchase, quantities: {})
      purchase.with_lock do
        ensure_open!(purchase)
        # Same order as a sale, so the two cannot deadlock.
        purchase.pos_purchase_order_lines.includes(:pos_ingredient).sort_by { |line| line.pos_ingredient_id.to_i }.each do |line|
          arrived = parse(quantities.fetch(line.id.to_s, line.quantity))
          line.update!(received_quantity: arrived)
          next if arrived.zero? || line.pos_ingredient.nil?

          StockService.adjust(
            line.pos_ingredient, kind: "purchase", quantity: arrived, user: @user,
            unit_cost: (line.unit_cost if line.total_cost.positive?), reason: "Purchase order #{purchase.id}"
          )
        end
        purchase.update!(status: :received, received_at: Time.current)
      end
      purchase
    end

    def cancel(purchase)
      purchase.with_lock do
        ensure_open!(purchase)
        purchase.cancelled!
      end
      purchase
    end

    private

    def ensure_open!(purchase)
      raise Error, "This purchase order is already #{purchase.status}." unless purchase.ordered?
    end

    def parse(quantity)
      amount = BigDecimal(quantity.to_s, exception: false)
      return amount if amount&.finite? && amount >= 0

      raise Error, "Quantity must be zero or more."
    end
  end
end
