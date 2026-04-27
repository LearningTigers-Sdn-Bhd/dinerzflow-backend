# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Webhooks::Recommendations", type: :request do
  let(:user) { create(:user) }
  let(:api_key) { create(:api_key, user: user) }
  let(:restaurant) { create(:restaurant) }
  let!(:restaurant_user) { create(:restaurant_user, restaurant: restaurant, user: user, role: :owner) }
  let(:headers) { { "Authorization" => "Bearer #{api_key.raw_token}" } }
  let!(:first_recommendation) { create(:restaurant_recommendation, restaurant: restaurant) }
  let!(:second_recommendation) { create(:restaurant_recommendation, restaurant: restaurant) }
  let!(:customer) { create(:customer, restaurant: restaurant, phone: "+60123456789") }

  it "returns recommendations for a restaurant by public_id", openapi: { summary: "Get Recommendations (Webhook)", tags: [ "Webhooks" ], "x-access-level": "public" } do
    get "/api/v2/webhooks/recommendations", params: { restaurant_id: restaurant.public_id }, headers: headers

    expect(response).to have_http_status(:ok)
    json = JSON.parse(response.body)
    expect(json["data"].map { |row| row["id"] }).to eq([ first_recommendation.public_id, second_recommendation.public_id ])
  end

  it "accepts phone for loyalty point side effects without exposing customer data", openapi: { summary: "Get Recommendations (Webhook)", tags: [ "Webhooks" ], "x-access-level": "public" } do
    points = Customers::LoyaltyPointsService::RECOMMENDATIONS_VIEWED_POINTS

    expect do
      get "/api/v2/webhooks/recommendations", params: { restaurant_id: restaurant.public_id, phone: customer.phone }, headers: headers
    end.to change(CustomerLoyaltyPointTransaction, :count).by(points.positive? ? 1 : 0)

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include(customer.phone)
    expect(response.body).not_to include(customer.public_id)
  end
end
