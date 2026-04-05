# frozen_string_literal: true

FactoryBot.define do
  factory :customer_label do
    customer
    custom_label do
      association :custom_label, restaurant: customer.restaurant
    end
    value { "Nasi Lemak" }
  end
end
