# frozen_string_literal: true

class CustomerVoucher < ApplicationRecord
  # Lifecycle States
  ACTIVE_STATE = "active"
  ARCHIVED_STATE = "archived"
  PENDING_POS_STATE = "pending_pos"
  REDEEMED_STATE = "redeemed"

  enum :lifecycle_state, {
    active: ACTIVE_STATE,
    archived: ARCHIVED_STATE,
    pending_pos: PENDING_POS_STATE,
    redeemed: REDEEMED_STATE
  }, default: ACTIVE_STATE

  belongs_to :customer
  belongs_to :voucher
  has_many :redemptions, class_name: "CustomerVoucherRedemption", dependent: :destroy

  validates :public_id, presence: true, uniqueness: true, on: :update
  validates :customer_id, uniqueness: { scope: :voucher_id, message: "has already received this voucher" }
  validate :within_redemption_limit

  def redeem_count
    redemptions.count
  end

  def redeemed_at
    redemptions.order(redeemed_at: :desc).first&.redeemed_at
  end

  def available_redemptions
    voucher.max_redemption - redeem_count
  end

  def can_redeem?
    redeem_count < voucher.max_redemption
  end

  private

  def within_redemption_limit
    return unless voucher

    if redeem_count > voucher.max_redemption
      errors.add(:base, "cannot exceed voucher maximum redemptions")
    end
  end
end
