# frozen_string_literal: true

# What a restaurant ordered from a supplier. Stock goes up only when it is received.
class PosPurchaseOrder < ApplicationRecord
  belongs_to :restaurant
  belongs_to :pos_supplier
  belongs_to :user, optional: true
  has_many :pos_purchase_order_lines, dependent: :delete_all

  enum :status, { ordered: 0, received: 1, cancelled: 2 }

  validates :note, length: { maximum: 500 }
end
