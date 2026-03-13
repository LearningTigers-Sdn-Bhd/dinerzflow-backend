# frozen_string_literal: true

class CustomerVoucher < ApplicationRecord
  belongs_to :customer
  belongs_to :voucher

  validates :public_id, presence: true, uniqueness: true, on: :update
  validates :customer_id, uniqueness: { scope: :voucher_id, message: "has already received this voucher" }
  validate :within_redemption_limit

  def available_redemptions
    voucher.max_redemption - redeem_count
  end

  def can_redeem?
    redeem_count < voucher.max_redemption
  end

  private

  def within_redemption_limit
    return unless voucher && redeem_count

    if redeem_count > voucher.max_redemption
      errors.add(:redeem_count, "cannot exceed voucher maximum redemptions")
    end
  end
end
