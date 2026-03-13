# frozen_string_literal: true

FactoryBot.define do
  factory :customer_voucher do
    customer
    voucher
    distributed_at { Time.current }
    redeem_count { 0 }
  end
end
