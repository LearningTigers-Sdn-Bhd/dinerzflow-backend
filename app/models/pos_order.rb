# frozen_string_literal: true

class PosOrder < ApplicationRecord
  include V2::PublicIdGenerator

  belongs_to :restaurant
  belongs_to :table, optional: true
  belongs_to :customer, optional: true
  belongs_to :customer_voucher, optional: true
  belongs_to :opened_by, class_name: "User", optional: true
  # The dish a free item voucher pays for.
  belongs_to :discount_line, class_name: "PosOrderLine", optional: true
  belongs_to :voucher_redemption, class_name: "CustomerVoucherRedemption", optional: true
  # The LHDN document that reports this sale, its own or a monthly one.
  belongs_to :pos_einvoice, optional: true
  has_many :pos_order_lines, -> { order(:id) }, dependent: :destroy
  has_many :pos_payments, -> { order(:id) }, dependent: :destroy

  include PosLive

  enum :order_type, { dine_in: 0, takeaway: 1 }, validate: true
  enum :status, { open: 0, paid: 1, voided: 2 }
  enum :discount_type, { percentage: 0, fixed: 1, free_item: 2 }, prefix: :discount, validate: { allow_nil: true }

  # Orders that moved money in the shift, refunds included, and free orders that closed during it.
  scope :in_shift, ->(shift) do
    where(id: PosPayment.where(pos_shift: shift).select(:pos_order_id)).or(
      where(closed_at: shift.created_at..shift.closed_at)
        .where("NOT EXISTS (SELECT 1 FROM pos_payments WHERE pos_payments.pos_order_id = pos_orders.id)")
    )
  end

  validates :guests, numericality: { only_integer: true, in: 1..999 }
  validates :subtotal, :total, numericality: { less_than: 100_000_000 }
  validates :discount_value, numericality: { greater_than: 0, less_than: 1_000_000 }, if: -> { discount_percentage? || discount_fixed? }
  validates :discount_value, numericality: { less_than_or_equal_to: 100 }, if: :discount_percentage?

  validates :service_charge_rate, :tax_rate, numericality: { in: 0..100 }

  # However the bill closed: paid, voided, merged, or a dish taken off.
  after_update_commit :stop_payment_links, unless: :open?

  # Orders that the previous release wrote during an upgrade have no number of the day.
  def daily_number
    super || number
  end

  # Service charge is left out of the taxable base (RMCD Service Tax Policy 3/2024, Amendment 1).
  def recalculate
    self.subtotal = pos_order_lines.reject(&:voided?).sum(BigDecimal("0"), &:total)
    self.discount_amount = [ raw_discount, subtotal ].min
    net = subtotal - discount_amount
    self.service_charge_amount = (net * service_charge_rate / 100).round(2)
    self.tax_amount = (net * tax_rate / 100).round(2)
    self.total = net + service_charge_amount + tax_amount
  end

  def paid_amount
    pos_payments.reject(&:refund?).sum(BigDecimal("0"), &:amount)
  end

  def refunded_amount
    pos_payments.select(&:refund?).sum(BigDecimal("0"), &:amount)
  end

  def net_paid
    paid_amount - refunded_amount
  end

  def tip_amount
    pos_payments.sum(BigDecimal("0"), &:tip)
  end

  # A settled bill owes nothing, even after a refund.
  def balance
    open? ? total - net_paid : BigDecimal("0")
  end

  # Nil once the free dish is removed or voided.
  def free_line
    pos_order_lines.find { |line| line.id == discount_line_id && !line.voided? }
  end

  private

  def stop_payment_links
    Pos::CancelOnlinePaymentsJob.perform_later(self) if PosOnlinePayment.pending.exists?(pos_order_id: id)
  end

  def raw_discount
    return BigDecimal("0") if discount_type.nil?
    return free_line&.unit_price || BigDecimal("0") if discount_free_item?

    discount_percentage? ? (subtotal * discount_value / 100).round(2) : discount_value
  end
end
