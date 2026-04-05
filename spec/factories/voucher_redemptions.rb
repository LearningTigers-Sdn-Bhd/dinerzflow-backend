# frozen_string_literal: true

FactoryBot.define do
  factory :voucher_redemption do
    customer_voucher { nil }
    public_id { "" }
    redeemed_at { "2026-03-16 11:47:42" }
    metadata { "" }
  end
end
