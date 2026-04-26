# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Dashboard::Overviews", type: :request do
  let(:user) { create(:user) }
  let(:restaurant) { create(:restaurant) }
  let!(:restaurant_user) { create(:restaurant_user, user: user, restaurant: restaurant, role: :admin) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:overview_url) { "/api/v2/dashboard/overview" }

  describe "GET /api/v2/dashboard/overview" do
    context "when authenticated" do
      it "returns a successful response with standard envelope", openapi: { summary: "Get Dashboard Overview", "x-access-level": "public" } do
        get overview_url, headers: auth_headers
        expect(response).to have_http_status(:success)
        
        json = JSON.parse(response.body)
        expect(json).to include("data", "meta", "errors")
        expect(json["errors"]).to be_nil
      end

      it "returns the correct metrics and recent restaurants", openapi: { summary: "Get Dashboard Overview", "x-access-level": "public" } do
        get overview_url, headers: auth_headers
        json = JSON.parse(response.body)

        expect(json["data"]).to include("metrics", "recent_restaurants")
        expect(json["data"]["metrics"]).to include(
          "total_restaurants",
          "weekly_bookings",
          "active_vouchers",
          "unread_alerts"
        )
        expect(json["data"]["recent_restaurants"]).to be_an(Array)
      end
    end

    context "when unauthenticated" do
      it "returns unauthorized in V2 format" do
        get overview_url, headers: { "Accept" => "application/json" }
        expect(response).to have_http_status(:unauthorized)
        
        json = JSON.parse(response.body)
        expect(json["errors"]).to be_present
        expect(json["errors"].first["code"]).to eq("unauthorized")
      end
    end
  end
end
