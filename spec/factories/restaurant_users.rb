FactoryBot.define do
  factory :restaurant_user do
    restaurant
    user
    role { :member }
  end
end
