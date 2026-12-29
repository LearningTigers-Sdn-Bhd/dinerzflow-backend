# frozen_string_literal: true

FactoryBot.define do
  factory :pos_category do
    restaurant
    sequence(:name) { |n| "Category #{n}" }
  end

  factory :pos_item do
    restaurant
    pos_category { association :pos_category, restaurant: restaurant }
    sequence(:name) { |n| "Dish #{n}" }
    price { 10 }
  end

  factory :pos_ingredient do
    restaurant
    sequence(:name) { |n| "Ingredient #{n}" }
    unit { "g" }
    stock { 1000 }
    unit_cost { "0.01" }
  end

  factory :pos_einvoice_profile do
    restaurant
    enabled { true }
    client_id { "client" }
    client_secret { "secret" }
    legal_name { "Kopitiam Sdn Bhd" }
    tin { "C12345678900" }
    registration_number { "202001012345" }
    msic_code { "56101" }
    business_activity { "Restaurant" }
    email { "tax@example.com" }
    phone { "+60123456789" }
    address { "1 Jalan Satu" }
    city { "Kota Kinabalu" }
    postcode { "88000" }
    state_code { "12" }
  end
end
