# frozen_string_literal: true

class CustomerLoyaltyPoint < ApplicationRecord
  belongs_to :customer

  validates :current_points,
    :lifetime_earned_points,
    :lifetime_redeemed_points,
    :lifetime_expired_points,
    numericality: { only_integer: true, greater_than_or_equal_to: 0 }
end
