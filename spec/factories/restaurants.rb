# frozen_string_literal: true

FactoryBot.define do
  factory :restaurant do
    name { Faker::Company.name }
    slug { Faker::Internet.unique.slug }
    description { Faker::Lorem.sentence }
    timezone { "Asia/Kuala_Lumpur" }
    lifecycle_state { :active }
    payment_status { false }

    trait :utc_timezone do
      timezone { "UTC" }
    end

    trait :singapore_timezone do
      timezone { "Asia/Singapore" }
    end
  end
end
