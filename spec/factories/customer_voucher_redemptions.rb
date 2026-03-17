# frozen_string_literal: true

FactoryBot.define do
  factory :customer_voucher_redemption do
    customer_voucher
    redeemer { association :user }
    redeemed_at { Time.current }
    original_transaction_amount { 100.0 }
    final_transaction_amount { 90.0 }
    discounted_transaction_amount { 10.0 }
  end
end
