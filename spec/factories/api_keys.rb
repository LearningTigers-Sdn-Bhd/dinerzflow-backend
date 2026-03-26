# frozen_string_literal: true

FactoryBot.define do
  factory :api_key do
    user
    name { "My API Key" }
  end
end
