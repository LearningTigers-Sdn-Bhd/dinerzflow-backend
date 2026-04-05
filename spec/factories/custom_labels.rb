# frozen_string_literal: true

FactoryBot.define do
  factory :custom_label do
    restaurant
    label { Faker::Lorem.word.capitalize }
    payload { "favouriteFood" }
  end
end
