# frozen_string_literal: true

class PosShift < ApplicationRecord
  belongs_to :restaurant
  belongs_to :pos_register
  belongs_to :opened_by, class_name: "User"
  belongs_to :closed_by, class_name: "User", optional: true
  has_many :pos_payments, dependent: :restrict_with_exception
  has_many :pos_cash_movements, dependent: :destroy

  include PosLive

  scope :open, -> { where(closed_at: nil) }

  validates :opening_cash, numericality: { greater_than_or_equal_to: 0, less_than: 100_000_000 }
  validates :counted_cash, numericality: { greater_than_or_equal_to: 0, less_than: 100_000_000 }, allow_nil: true

  def open?
    closed_at.nil?
  end

  def cash_in_drawer
    cash = pos_payments.cash
    opening_cash +
      cash.payments.sum("amount + rounding + tip") - cash.refunds.sum("amount + rounding") +
      pos_cash_movements.paid_in.sum(:amount) - pos_cash_movements.paid_out.sum(:amount)
  end

  def variance
    counted_cash - expected_cash if counted_cash && expected_cash
  end
end
