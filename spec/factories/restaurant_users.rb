# frozen_string_literal: true

FactoryBot.define do
  factory :restaurant_user do
    restaurant
    user
    role { :member }
  end
end
