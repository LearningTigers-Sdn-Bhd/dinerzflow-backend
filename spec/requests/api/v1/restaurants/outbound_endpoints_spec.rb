# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V1::Restaurants::OutboundEndpoints", type: :request do
  let(:user) { create(:user) }
  let(:restaurant) { create(:restaurant) }
  let(:headers) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    { "Authorization" => "Bearer #{token}" }
  end

  before do
    create(:restaurant_user, restaurant: restaurant, user: user, role: role)
  end

  context "as owner" do
    let(:role) { "owner" }

    describe "GET /api/v1/restaurants/:restaurant_id/outbound_endpoints" do
      it "returns features based on enabled restaurant features" do
        create(:outbound_webhook, restaurant: restaurant, feature: :customer, webhook_url: "https://cust.com")

        get api_v1_restaurant_outbound_endpoints_path(restaurant.public_id), headers: headers

        expect(response).to have_http_status(:success)
        json = JSON.parse(response.body)
        data = json["data"]

        # table_reservation is hidden by default since it's not enabled
        expect(data.size).to eq(2)
        expect(data).to include(
          { "feature" => "customer", "webhook_url" => "https://cust.com" },
          { "feature" => "voucher", "webhook_url" => nil }
        )
      end

      it "includes table_reservation when the feature is enabled" do
        create(:restaurant_feature, restaurant: restaurant, feature: "table_reservation")

        get api_v1_restaurant_outbound_endpoints_path(restaurant.public_id), headers: headers

        expect(response).to have_http_status(:success)
        json = JSON.parse(response.body)
        data = json["data"]

        expect(data.size).to eq(3)
        expect(data).to include(
          { "feature" => "customer", "webhook_url" => nil },
          { "feature" => "voucher", "webhook_url" => nil },
          { "feature" => "table_reservation", "webhook_url" => nil }
        )
      end
    end

    describe "PATCH /api/v1/restaurants/:restaurant_id/outbound_endpoints" do
      let(:params) do
        {
          outbound_webhook: {
            feature: "voucher",
            webhook_url: "https://vouch.com"
          }
        }
      end

      it "upserts the outbound webhook" do
        # First creation
        patch api_v1_restaurant_outbound_endpoints_path(restaurant.public_id), params: params, headers: headers
        expect(response).to have_http_status(:success)
        expect(restaurant.outbound_webhooks.find_by(feature: "voucher").webhook_url).to eq("https://vouch.com")

        # Second update
        params[:outbound_webhook][:webhook_url] = "https://newvouch.com"
        patch api_v1_restaurant_outbound_endpoints_path(restaurant.public_id), params: params, headers: headers
        expect(response).to have_http_status(:success)
        expect(restaurant.outbound_webhooks.find_by(feature: "voucher").webhook_url).to eq("https://newvouch.com")
        expect(restaurant.outbound_webhooks.count).to eq(1)
      end

      it "returns error for invalid params" do
        params[:outbound_webhook][:webhook_url] = "invalid"
        patch api_v1_restaurant_outbound_endpoints_path(restaurant.public_id), params: params, headers: headers
        expect(response).to have_http_status(:unprocessable_content)
      end
    end
  end

  context "as member" do
    let(:role) { "member" }

    describe "GET /api/v1/restaurants/:restaurant_id/outbound_endpoints" do
      it "returns forbidden" do
        get api_v1_restaurant_outbound_endpoints_path(restaurant.public_id), headers: headers
        expect(response).to have_http_status(:forbidden)
      end
    end
  end
end
