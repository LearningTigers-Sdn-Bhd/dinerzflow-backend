# frozen_string_literal: true

# total_cost is the price of the whole quantity ordered.
class PosPurchaseOrderLine < ApplicationRecord
  belongs_to :pos_purchase_order
  belongs_to :pos_ingredient, optional: true

  validates :quantity, numericality: { greater_than: 0, less_than: 10_000_000 }
  validates :total_cost, numericality: { greater_than_or_equal_to: 0, less_than: 10_000_000 }

  def unit_cost
    (total_cost / quantity).round(4)
  end
end
