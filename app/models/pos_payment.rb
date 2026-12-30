# frozen_string_literal: true

# amount is what counts towards the bill. The tip sits on top of it. Money that moves is amount + rounding + tip.
class PosPayment < ApplicationRecord
  belongs_to :pos_order
  belongs_to :pos_shift
  belongs_to :user
  belongs_to :refund_of, class_name: "PosPayment", optional: true
  # The LHDN document that already accounts for this refund.
  belongs_to :pos_einvoice, optional: true

  # online is money through the gateway. Only Pos::OnlinePaymentService records it. The others are the word of the staff.
  enum :payment_method, { cash: 0, card: 1, ewallet: 2, duitnow_qr: 3, online: 4 }, validate: true

  scope :payments, -> { where(refund_of_id: nil) }
  scope :refunds, -> { where.not(refund_of_id: nil) }

  validates :amount, numericality: { greater_than: 0 }
  validates :tip, numericality: { greater_than_or_equal_to: 0, less_than: 1_000_000 }
  validates :idempotency_key, presence: true
  validates :reason, presence: true, if: :refund?

  def refund?
    refund_of_id.present?
  end

  def change
    tendered - amount - rounding - tip if tendered
  end
end
