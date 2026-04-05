# frozen_string_literal: true

FactoryBot.define do
  factory :reservation do
    association :customer
    party_size { 2 }
    start_time { Time.current + 1.day }
    end_time { Time.current + 1.day + 2.hours }
    status { :confirmed }
    notes { "Special request" }
  end
end
