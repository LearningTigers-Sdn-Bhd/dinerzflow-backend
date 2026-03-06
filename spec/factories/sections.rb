FactoryBot.define do
  factory :section do
    sequence(:name) { |n| "Section #{n}" }
    association :restaurant
  end
end
