# frozen_string_literal: true

FactoryBot.define do
  factory :customer_loyalty_point do
    customer
    current_points { 0 }
    lifetime_earned_points { 0 }
    lifetime_redeemed_points { 0 }
    lifetime_expired_points { 0 }
  end
end
