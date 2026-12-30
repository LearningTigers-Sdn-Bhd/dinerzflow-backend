# frozen_string_literal: true

module Pos
  # Every stock change goes through here: it locks the ingredient, moves the balance and writes the ledger.
  class StockService
    class << self
      # Takes the recipe out of stock when a line goes to the kitchen, and stamps the cost so later prices do not rewrite it.
      # Stock may go below zero: the food left the kitchen, whatever the count said.
      def consume(line, user:)
        recipe = line.pos_item&.pos_recipe_lines.to_a.select { |row| row.applies_to?(line.modifiers) }
        return if recipe.empty?

        needed = recipe.group_by(&:pos_ingredient_id).transform_values { |rows| rows.sum(&:quantity) }
        # Same order everywhere, so two sales cannot deadlock.
        ingredients = PosIngredient.where(id: needed.keys).order(:id).lock.to_a
        ingredients.each do |ingredient|
          move(ingredient, kind: :sale, quantity: -needed[ingredient.id] * line.quantity, user: user, line: line)
        end
        line.unit_cost = ingredients.sum(BigDecimal("0")) { |ingredient| ingredient.unit_cost * needed[ingredient.id] }.round(4)
        line.consumption = needed.map { |id, quantity| { "ingredient_id" => id, "quantity" => quantity.to_s } }
      end

      # Puts a voided line back on the shelf.
      def return_line(line, user:)
        used = line.consumption.to_h { |row| [ row["ingredient_id"], BigDecimal(row["quantity"]) ] }
        PosIngredient.where(id: used.keys).order(:id).lock.each do |ingredient|
          move(ingredient, kind: :void_return, quantity: used[ingredient.id] * line.quantity, user: user, line: line)
        end
        line.update!(consumption: [], unit_cost: 0)
      end

      # kind is purchase, waste or stock_count. A count gives the quantity on the shelf, not the difference.
      def adjust(ingredient, kind:, quantity:, user:, unit_cost: nil, reason: nil)
        quantity = parse(quantity, "Quantity", 3)
        ingredient.with_lock do
          case kind
          when "purchase"
            raise Error, "Quantity must be more than zero." if quantity.zero?

            receive(ingredient, quantity, unit_cost) if unit_cost.present?
            move(ingredient, kind: kind, quantity: quantity, user: user, reason: reason)
          when "waste"
            raise Error, "Quantity must be more than zero." if quantity.zero?
            raise Error, "Give a reason." if reason.blank?

            move(ingredient, kind: kind, quantity: -quantity, user: user, reason: reason)
          when "stock_count"
            move(ingredient, kind: kind, quantity: quantity - ingredient.stock, user: user, reason: reason)
          else
            raise Error, "kind must be purchase, waste or stock_count."
          end
        end
        ingredient
      end

      private

      # Weighted average of what is on the shelf and what came in.
      def receive(ingredient, quantity, unit_cost)
        cost = parse(unit_cost, "Cost", 4)
        on_hand = [ ingredient.stock, BigDecimal("0") ].max
        ingredient.unit_cost = ((on_hand * ingredient.unit_cost + quantity * cost) / (on_hand + quantity)).round(4)
      end

      def move(ingredient, kind:, quantity:, user:, line: nil, reason: nil)
        ingredient.stock += quantity
        ingredient.save!
        ingredient.pos_stock_movements.create!(
          kind: kind, quantity: quantity, unit_cost: ingredient.unit_cost, user: user, pos_order_line: line,
          reason: reason.presence
        )
      end

      def parse(value, field, scale)
        amount = BigDecimal(value.to_s, exception: false)
        return amount if amount&.finite? && amount >= 0 && amount < 10_000_000 && amount == amount.round(scale)

        raise Error, "#{field} must be a positive number with at most #{scale} decimals."
      end
    end
  end
end
