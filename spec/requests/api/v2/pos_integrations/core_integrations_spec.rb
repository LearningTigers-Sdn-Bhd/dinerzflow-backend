# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::PosIntegrations::CoreIntegrations", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }
  let!(:feature) { create(:restaurant_feature, restaurant: restaurant, feature: :pos_system_integration, config: { brand_name: "loyverse", access_token: "valid" }) }
  let!(:assignment) { create(:restaurant_user, restaurant: restaurant, user: user, role: :owner) }

  describe "POST /api/v2/restaurants/:restaurant_id/pos-integrations/health-check" do
    it "returns success when connection is healthy" do
      expect_any_instance_of(PosIntegrations::MainService).to receive(:ping).and_return(true)
      
      post "/api/v2/restaurants/#{restaurant.public_id}/pos-integrations/health-check", headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["data"]["is_connected"]).to be true
    end

    it "returns error when connection fails" do
      expect_any_instance_of(PosIntegrations::MainService).to receive(:ping).and_return(false)
      
      post "/api/v2/restaurants/#{restaurant.public_id}/pos-integrations/health-check", headers: auth_headers

      expect(response).to have_http_status(:service_unavailable)
    end
  end

  describe "POST /api/v2/restaurants/:restaurant_id/pos-integrations/sync-customers" do
    it "triggers a sync successfully for 'all' type" do
      post "/api/v2/restaurants/#{restaurant.public_id}/pos-integrations/sync-customers", params: { to: "all" }, headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["data"]["message"]).to match(/Customer synchronization \(all\) triggered successfully/)
    end

    it "triggers a pull sync successfully" do
      post "/api/v2/restaurants/#{restaurant.public_id}/pos-integrations/sync-customers", params: { to: "pull" }, headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["data"]["message"]).to match(/Customer synchronization \(pull\) triggered successfully/)
    end

    it "returns forbidden if the POS feature is not enabled" do
      feature.destroy
      post "/api/v2/restaurants/#{restaurant.public_id}/pos-integrations/sync-customers", headers: auth_headers

      expect(response).to have_http_status(:forbidden)
    end
  end
end
