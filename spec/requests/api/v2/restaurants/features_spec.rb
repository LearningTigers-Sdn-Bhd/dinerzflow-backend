# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Restaurants::Features", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }
  let!(:feature) do
    create(:restaurant_feature, restaurant: restaurant, feature: :pos_system_integration, is_enabled: false, config: { domain_name: "saved.example.com" })
  end

  describe "GET /api/v2/restaurants/:restaurant_id/features" do
    it "lists the feature states", openapi: { summary: "List Restaurant Features", "x-access-level": "public" } do
      get "/api/v2/restaurants/#{restaurant.public_id}/features", headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["data"]).to include(include("feature" => "pos_system_integration", "enabled" => false))
    end
  end

  describe "GET /api/v2/restaurants/:restaurant_id/features/:feature" do
    it "returns a disabled payload for a missing feature", openapi: { summary: "Get Restaurant Feature", "x-access-level": "public" } do
      get "/api/v2/restaurants/#{restaurant.public_id}/features/table_reservation", headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["data"]).to eq(
        "feature" => "table_reservation",
        "enabled" => false,
        "config" => nil
      )
    end
  end

  describe "PUT /api/v2/restaurants/:restaurant_id/features/:feature" do
    it "upserts a feature", openapi: { summary: "Enable/Update Restaurant Feature", "x-access-level": "public" } do
      put "/api/v2/restaurants/#{restaurant.public_id}/features/pos_system_integration",
        params: { config: { domain_name: "new.example.com" } },
        headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json.dig("data", "feature")).to eq("pos_system_integration")
      expect(json.dig("data", "enabled")).to eq(true)
      expect(json.dig("data", "config", "domain_name")).to eq("new.example.com")
    end
  end

  describe "DELETE /api/v2/restaurants/:restaurant_id/features/:feature" do
    it "disables the feature", openapi: { summary: "Disable Restaurant Feature", "x-access-level": "public" } do
      delete "/api/v2/restaurants/#{restaurant.public_id}/features/pos_system_integration", headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(feature.reload).not_to be_enabled
      expect(JSON.parse(response.body).dig("data", "enabled")).to eq(false)
    end
  end
end
