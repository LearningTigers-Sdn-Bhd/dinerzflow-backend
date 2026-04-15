# frozen_string_literal: true

FactoryBot.define do
  factory :customer_review do
    customer
    star { 5 }
    message { "Amazing food and service." }
    proof_img_url { "https://example.com/proof.jpg" }
    completed_at { Time.current }
  end
end
