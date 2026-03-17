# frozen_string_literal: true

class CustomerVoucherRedemption < ApplicationRecord
  belongs_to :customer_voucher
  belongs_to :redeemer, class_name: 'User', optional: true

  validates :redeemed_at, presence: true
  validate :customer_voucher_can_be_redeemed, on: :create

  before_validation :set_redeemed_at, on: :create

  private

  def set_redeemed_at
    self.redeemed_at ||= Time.current
  end

  def customer_voucher_can_be_redeemed
    return unless customer_voucher
    
    unless customer_voucher.can_redeem?
      errors.add(:base, "Maximum redemptions reached for this voucher.")
    end
  end
end
