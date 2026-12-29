# frozen_string_literal: true

module Pos
  module Money
    CASH_STEP = BigDecimal("0.05")

    def self.parse(value, field)
      amount = BigDecimal(value.to_s, exception: false)
      return amount if amount&.finite? && amount >= 0 && amount < 100_000_000 && amount == amount.round(2)

      raise Error, "#{field} must be a positive amount with at most 2 decimals."
    end

    # Malaysia has no 1 sen coin, so cash settles to the nearest 5 sen.
    def self.round_cash(amount)
      (amount / CASH_STEP).round * CASH_STEP
    end
  end
end
