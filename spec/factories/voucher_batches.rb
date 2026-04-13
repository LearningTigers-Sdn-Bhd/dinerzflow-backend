# frozen_string_literal: true

FactoryBot.define do
  factory :voucher_batch do
    association :restaurant
    scope { "selective" }
    event_message { "festives" }
  end
end
