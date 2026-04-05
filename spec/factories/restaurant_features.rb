# frozen_string_literal: true

FactoryBot.define do
  factory :restaurant_feature do
    restaurant
    feature { :table_reservation }
  end
end
