# frozen_string_literal: true

FactoryBot.define do
  factory :customer_voucher do
    customer
    voucher
    distributed_at { Time.current }

    trait :redeemed do
      after(:create) do |cv|
        create(:customer_voucher_redemption, customer_voucher: cv)
      end
    end
  end
end
