# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Restaurants::Recommendations", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }
  let!(:recommendations) { create_list(:restaurant_recommendation, 3, restaurant: restaurant) }

  describe "GET /api/v2/recommendations" do
    it "returns list of recommendations with the V2 envelope", openapi: { summary: "List Recommendations", "x-access-level": "public" } do
      get "/api/v2/recommendations", params: { restaurant_id: restaurant.public_id }, headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["errors"]).to be_nil
      expect(json["data"].length).to eq(3)
      expect(json["data"].map { |r| r["send_order"] }).to eq([ 1, 2, 3 ])
    end
  end

  describe "GET /api/v2/recommendations/:id" do
    it "returns a single recommendation", openapi: { summary: "Get Recommendation", "x-access-level": "public" } do
      recommendation = recommendations.first
      get "/api/v2/recommendations/#{recommendation.public_id}", params: { restaurant_id: restaurant.public_id }, headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["data"]["id"]).to eq(recommendation.public_id)
    end
  end

  describe "POST /api/v2/recommendations" do
    it "creates a recommendation", openapi: { summary: "Create Recommendation", "x-access-level": "public" } do
      post "/api/v2/recommendations",
        params: { 
          restaurant_id: restaurant.public_id,
          name: "New Recommendation", media_type: "image", message: "Check this out" 
        },
        headers: auth_headers

      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json["data"]["name"]).to eq("New Recommendation")
    end
  end

  describe "PATCH /api/v2/recommendations/:id" do
    it "updates a recommendation", openapi: { summary: "Update Recommendation", "x-access-level": "public" } do
      recommendation = recommendations.first
      patch "/api/v2/recommendations/#{recommendation.public_id}",
        params: { 
          restaurant_id: restaurant.public_id,
          name: "Updated Name" 
        },
        headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(recommendation.reload.name).to eq("Updated Name")
    end
  end

  describe "DELETE /api/v2/recommendations/:id" do
    it "deletes a recommendation", openapi: { summary: "Delete Recommendation", "x-access-level": "public" } do
      recommendation = recommendations.first
      expect {
        delete "/api/v2/recommendations/#{recommendation.public_id}", 
          params: { restaurant_id: restaurant.public_id },
          headers: auth_headers
      }.to change(RestaurantRecommendation, :count).by(-1)

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["data"]["purged"]).to be true
    end
  end

  describe "PATCH /api/v2/recommendations/order" do
    it "reorders recommendations", openapi: { summary: "Reorder Recommendations", "x-access-level": "public" } do
      first, second, third = recommendations
      patch "/api/v2/recommendations/order",
        params: {
          restaurant_id: restaurant.public_id,
          ordered_public_ids: [ third.public_id, first.public_id, second.public_id ]
        },
        headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["data"].map { |r| r["id"] }).to eq([ third.public_id, first.public_id, second.public_id ])
      expect(json["data"].map { |r| r["send_order"] }).to eq([ 1, 2, 3 ])
    end
  end
end
