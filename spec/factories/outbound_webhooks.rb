# frozen_string_literal: true

FactoryBot.define do
  factory :outbound_webhook do
    association :restaurant
    feature { :customer }
    webhook_url { "https://example.com/webhook" }
  end
end
