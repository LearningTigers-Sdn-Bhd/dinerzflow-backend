FactoryBot.define do
  factory :premise_user do
    premise
    user
    role { :member }
  end
end
