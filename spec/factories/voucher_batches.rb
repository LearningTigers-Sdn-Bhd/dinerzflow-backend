# frozen_string_literal: true

FactoryBot.define do
  factory :voucher_batch do
    restaurant { nil }
    public_id { "MyString" }
    voucher_ids { "" }
    customer_ids { "" }
    scope { "MyString" }
    event_message { "MyString" }
  end
end
