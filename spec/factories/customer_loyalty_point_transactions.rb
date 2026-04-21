# frozen_string_literal: true

FactoryBot.define do
  factory :customer_loyalty_point_transaction do
    customer
    points { 10 }
    transaction_type { "earned" }
    metadata { {} }
  end
end
