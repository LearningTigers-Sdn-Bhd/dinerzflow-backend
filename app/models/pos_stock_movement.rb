# frozen_string_literal: true

# The stock ledger. quantity is signed: positive adds stock.
class PosStockMovement < ApplicationRecord
  belongs_to :pos_ingredient
  belongs_to :user, optional: true
  belongs_to :pos_order_line, optional: true

  enum :kind, { purchase: 0, sale: 1, void_return: 2, waste: 3, stock_count: 4 }
end
