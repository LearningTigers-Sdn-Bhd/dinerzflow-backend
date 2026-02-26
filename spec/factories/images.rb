FactoryBot.define do
  factory :image do
    imageable { nil }
    image_token { "" }
    position { 1 }
  end
end
