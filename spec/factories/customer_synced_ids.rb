# frozen_string_literal: true

FactoryBot.define do
  factory :customer_synced_id do
    customer
    brand_name { "loyverse" }
    external_id { SecureRandom.hex(8) }
    metadata { {} }
  end
end
