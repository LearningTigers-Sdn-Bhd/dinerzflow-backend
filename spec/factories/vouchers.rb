# frozen_string_literal: true

FactoryBot.define do
  factory :voucher do
    restaurant
    name { "Summer Sale" }
    code { "SUMMER#{SecureRandom.hex(3).upcase}" }
    description { "Get 10% off your next order." }
    voucher_type { :percentage }
    value { 10.0 }
    lifecycle_state { :active }
    valid_from { Time.current }
    valid_until { 1.month.from_now }
    is_limited { false }
    max_redemption { 1 }
    is_public { false }

    trait :fixed do
      voucher_type { :fixed }
      value { 5.0 }
    end

    trait :free_items do
      voucher_type { :free_items }
      value { nil }
    end

    trait :archived do
      deleted_at { Time.current }
    end
  end
end
