# frozen_string_literal: true

FactoryBot.define do
  factory :customer_log do
    customer
    action_name { "visited" }
    action_description { "Customer visited the restaurant" }
  end
end
