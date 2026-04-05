# frozen_string_literal: true

FactoryBot.define do
  factory :table do
    association :section
    sequence(:table_number) { |n| "T#{n}" }
    capacity { 4 }
    shape { :small }
    pos_x { 0.0 }
    pos_y { 0.0 }
    maintenance_status { false }
  end
end
