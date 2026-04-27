# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Webhooks::Onboarding", type: :request do
  let(:user) { create(:user) }
  let(:api_key) { create(:api_key, user: user) }
  let(:restaurant) { create(:restaurant) }
  let!(:restaurant_user) { create(:restaurant_user, restaurant: restaurant, user: user, role: :owner) }
  let(:headers) { { "Authorization" => "Bearer #{api_key.raw_token}" } }

  describe "POST /api/v2/webhooks/onboarding/validate-customer" do
    it "validates a customer by restaurant public_id and phone", openapi: { summary: "Validate Customer (Webhook)", tags: [ "Webhooks" ], "x-access-level": "public" } do
      customer = create(:customer, restaurant: restaurant, phone: "1234567890", name: "John Doe")

      post "/api/v2/webhooks/onboarding/validate-customer",
        params: { restaurant_id: restaurant.public_id, phone: customer.phone },
        headers: headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["data"]).to include("exists" => true, "name" => "John Doe", "customer_public_id" => customer.public_id)
    end
  end

  describe "POST /api/v2/webhooks/onboarding/register" do
    it "registers a customer and normalizes labels", openapi: { summary: "Register Customer (Webhook)", tags: [ "Webhooks" ], "x-access-level": "public" } do
      custom_label = create(:custom_label, restaurant: restaurant, label: "Favorite Dish", payload: "favorite-dish")

      post "/api/v2/webhooks/onboarding/register",
        params: {
          restaurant_id: restaurant.public_id,
          phone: "5555555555",
          name: "New User",
          labels: { custom_label.payload => "Pizza" }
        },
        headers: headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json.dig("data", "customer", "phone")).to eq("5555555555")
      expect(json.dig("data", "customer", "labels")).to include(include("payload" => custom_label.payload, "value" => "Pizza"))
    end
  end

  describe "POST /api/v2/webhooks/onboarding/customer-review" do
    it "creates a review using phone lookup instead of customer_public_id", openapi: { summary: "Create Customer Review (Webhook)", tags: [ "Webhooks" ], "x-access-level": "public" } do
      customer = create(:customer, restaurant: restaurant, phone: "1112223333")

      post "/api/v2/webhooks/onboarding/customer-review",
        params: { restaurant_id: restaurant.public_id, phone: customer.phone, star: 4, message: "Great" },
        headers: headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json.dig("data", "customer", "public_id")).to eq(customer.public_id)
      expect(customer.reload.customer_reviews.count).to eq(1)
      expect(customer.customer_review.star).to eq(4)
    end

    it "fails when phone does not match an existing customer", openapi: { summary: "Create Customer Review (Webhook)", tags: [ "Webhooks" ], "x-access-level": "public" } do
      post "/api/v2/webhooks/onboarding/customer-review",
        params: { restaurant_id: restaurant.public_id, phone: "missing" },
        headers: headers

      expect(response).to have_http_status(:not_found)
    end
  end
end
