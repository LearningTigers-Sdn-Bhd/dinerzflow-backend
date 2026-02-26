FactoryBot.define do
  factory :restaurant do
    name { Faker::Company.name }
    slug { Faker::Internet.unique.slug }
    description { Faker::Lorem.sentence }
    active_status { true }
    payment_status { false }
  end
end
