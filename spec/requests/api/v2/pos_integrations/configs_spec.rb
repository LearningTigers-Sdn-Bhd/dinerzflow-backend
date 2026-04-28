# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::PosIntegrations::Configs", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }
  let!(:feature) { create(:restaurant_feature, restaurant: restaurant, feature: :pos_system_integration, config: { brand_name: "loyverse", access_token: "old_token" }) }
  let!(:assignment) { create(:restaurant_user, restaurant: restaurant, user: user, role: :owner) }

  describe "GET /api/v2/restaurants/:restaurant_id/pos-integrations/config" do
    it "returns the current POS configuration", openapi: { summary: "Get POS Configuration" } do
      allow_any_instance_of(PosIntegrations::MainService).to receive(:ping).and_return(true)

      get "/api/v2/restaurants/#{restaurant.public_id}/pos-integrations/config", headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["data"]).to include(
        "brand_name" => "loyverse",
        "is_connected" => true
      )
    end

    it "returns forbidden if the POS feature is not enabled" do
      feature.destroy
      get "/api/v2/restaurants/#{restaurant.public_id}/pos-integrations/config", headers: auth_headers

      expect(response).to have_http_status(:forbidden)
      expect(JSON.parse(response.body)["errors"].first["message"]).to match(/POS integration feature is not enabled/)
    end
  end

  describe "PUT /api/v2/restaurants/:restaurant_id/pos-integrations/config" do
    let(:valid_params) do
      {
        config: {
          brand_name: "loyverse",
          access_token: "new_valid_token"
        }
      }
    end

    it "updates the configuration if ping succeeds", openapi: { summary: "Update POS Configuration" } do
      # Mock the ping for the temporary feature object used for verification
      expect_any_instance_of(PosIntegrations::MainService).to receive(:ping).and_return(true)

      put "/api/v2/restaurants/#{restaurant.public_id}/pos-integrations/config", params: valid_params, headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["data"]).to include(
        "brand_name" => "loyverse",
        "is_connected" => true
      )
      expect(feature.reload.config["access_token"]).to eq("new_valid_token")
    end

    it "returns error if ping fails" do
      expect_any_instance_of(PosIntegrations::MainService).to receive(:ping).and_return(false)

      put "/api/v2/restaurants/#{restaurant.public_id}/pos-integrations/config", params: valid_params, headers: auth_headers

      expect(response).to have_http_status(:unprocessable_content)
      expect(JSON.parse(response.body)["errors"].first["message"]).to match(/Connection failed/)
      expect(feature.reload.config["access_token"]).to eq("old_token")
    end
  end
end
