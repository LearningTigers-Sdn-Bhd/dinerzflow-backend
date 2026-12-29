# frozen_string_literal: true

class PosOrderLine < ApplicationRecord
  belongs_to :pos_order
  belongs_to :pos_item, optional: true

  include PosLive

  enum :status, { draft: 0, sent: 1, ready: 2, served: 3, voided: 4 }

  validates :name, presence: true
  validates :quantity, numericality: { only_integer: true, in: 1..999 }

  # unit_price already includes the chosen modifiers.
  def total
    unit_price * quantity
  end

  # Ordered by the diner from the table QR code.
  def from_guest
    guest_batch.present?
  end

  private

  def pos_restaurant_id
    pos_order&.restaurant_id
  end
end
