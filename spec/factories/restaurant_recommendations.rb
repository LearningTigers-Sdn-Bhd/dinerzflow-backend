# frozen_string_literal: true

FactoryBot.define do
  factory :restaurant_recommendation do
    restaurant
    name { Faker::Commerce.product_name }
    media_type { :image }
    message { Faker::Lorem.sentence }

    trait :pdf do
      media_type { :pdf }
    end
  end
end
