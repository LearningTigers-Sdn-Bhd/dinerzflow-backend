# frozen_string_literal: true

FactoryBot.define do
  factory :reservation_table do
    association :reservation
    association :table
  end
end
