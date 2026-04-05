# frozen_string_literal: true

FactoryBot.define do
  factory :user_session do
    association :user
    token { SecureRandom.hex(32) }
    ip_address { "127.0.0.1" }
    user_agent { "TestAgent" }
    expires_at { 30.days.from_now }
    last_active_at { Time.current }
  end
end
