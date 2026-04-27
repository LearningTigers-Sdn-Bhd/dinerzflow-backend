# frozen_string_literal: true

FactoryBot.define do
  factory :customer do
    restaurant
    name { Faker::Name.name }
    sequence(:email) { |n| "customer#{n}@example.com" }
    phone { Faker::PhoneNumber.phone_number }
    gender { "male" }
    age { rand(18..80) }
    birth_date { Faker::Date.birthday(min_age: 18, max_age: 80) }
    lifecycle_state { :active }

    trait :archived do
      deleted_at { Time.current }
    end

    trait :no_email do
      email { nil }
    end
  end
end
