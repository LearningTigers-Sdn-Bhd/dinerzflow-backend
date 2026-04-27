# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::WebhookIntegrations", type: :request do
  let(:restaurant) { create(:restaurant) }
  let(:owner) { create(:user) }
  let!(:restaurant_user) { create(:restaurant_user, user: owner, restaurant: restaurant, role: :owner) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, owner) }
  let(:admin_user) { create(:user, role: :member) }
  let(:admin_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, admin_user) }

  before do
    create(:restaurant_user, user: admin_user, restaurant: restaurant, role: :admin)
  end

  describe "GET /api/v2/webhook-integrations" do
    it "returns configured and unconfigured integrations in the standard envelope", openapi: { summary: "List Webhook Integrations", "x-access-level": "public" } do
      create(:webhook_integration, restaurant: restaurant, feature: :customer, webhook_url: "https://example.com/customer")

      get "/api/v2/webhook-integrations", params: { restaurant_id: restaurant.public_id }, headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)

      expect(json["errors"]).to be_nil
      expect(json["data"]).to contain_exactly(
        include("feature" => "customer", "webhook_url" => "https://example.com/customer"),
        include("feature" => "voucher", "webhook_url" => nil)
      )
    end

    it "hides the table reservation integration when the feature is disabled", openapi: { summary: "List Webhook Integrations", "x-access-level": "public" } do
      get "/api/v2/webhook-integrations", params: { restaurant_id: restaurant.public_id }, headers: auth_headers

      expect(response).to have_http_status(:ok)
      features = JSON.parse(response.body).fetch("data").map { |integration| integration.fetch("feature") }

      expect(features).to contain_exactly("customer", "voucher")
    end

    it "includes the table reservation integration when the feature is enabled", openapi: { summary: "List Webhook Integrations", "x-access-level": "public" } do
      create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation, is_enabled: true)

      get "/api/v2/webhook-integrations", params: { restaurant_id: restaurant.public_id }, headers: auth_headers

      expect(response).to have_http_status(:ok)
      features = JSON.parse(response.body).fetch("data").map { |integration| integration.fetch("feature") }

      expect(features).to include("table_reservation")
    end

    it "returns not found for a missing restaurant scope", openapi: { summary: "List Webhook Integrations", "x-access-level": "public" } do
      get "/api/v2/webhook-integrations", headers: auth_headers

      expect(response).to have_http_status(:not_found)
      expect(JSON.parse(response.body).dig("errors", 0, "message")).to eq("Restaurant not found")
    end

    it "returns forbidden for unauthorized users", openapi: { summary: "List Webhook Integrations", "x-access-level": "public" } do
      other_user = create(:user)
      other_headers = Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, other_user)

      get "/api/v2/webhook-integrations", params: { restaurant_id: restaurant.public_id }, headers: other_headers

      expect(response).to have_http_status(:forbidden)
      expect(JSON.parse(response.body).dig("errors", 0, "code")).to eq("error")
    end

    it "returns forbidden for restaurant admins" do
      get "/api/v2/webhook-integrations", params: { restaurant_id: restaurant.public_id }, headers: admin_headers

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "PUT /api/v2/webhook-integrations/:feature" do
    it "creates a webhook integration", openapi: { summary: "Update Webhook Integration", "x-access-level": "public" } do
      put "/api/v2/webhook-integrations/customer",
        params: {
          restaurant_id: restaurant.public_id,
          webhook_integration: { webhook_url: "https://example.com/customer" }
        },
        headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(restaurant.webhook_integrations.find_by(feature: :customer)&.webhook_url).to eq("https://example.com/customer")
      expect(JSON.parse(response.body).fetch("data")).to include("feature" => "customer", "webhook_url" => "https://example.com/customer")
    end

    it "updates an existing webhook integration", openapi: { summary: "Update Webhook Integration", "x-access-level": "public" } do
      create(:webhook_integration, restaurant: restaurant, feature: :customer, webhook_url: "https://example.com/old")

      put "/api/v2/webhook-integrations/customer",
        params: {
          restaurant_id: restaurant.public_id,
          webhook_integration: { webhook_url: "https://example.com/new" }
        },
        headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(restaurant.webhook_integrations.find_by(feature: :customer)&.webhook_url).to eq("https://example.com/new")
    end

    it "deletes an existing webhook integration when submitted blank", openapi: { summary: "Update Webhook Integration", "x-access-level": "public" } do
      create(:webhook_integration, restaurant: restaurant, feature: :customer, webhook_url: "https://example.com/customer")

      expect do
        put "/api/v2/webhook-integrations/customer",
          params: {
            restaurant_id: restaurant.public_id,
            webhook_integration: { webhook_url: "" }
          },
          headers: auth_headers
      end.to change(WebhookIntegration, :count).by(-1)

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).fetch("data")).to include("feature" => "customer", "webhook_url" => nil)
    end

    it "returns null when clearing a webhook integration that does not exist", openapi: { summary: "Update Webhook Integration", "x-access-level": "public" } do
      put "/api/v2/webhook-integrations/customer",
        params: {
          restaurant_id: restaurant.public_id,
          webhook_integration: { webhook_url: "" }
        },
        headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).fetch("data")).to include("feature" => "customer", "webhook_url" => nil)
    end

    it "returns validation errors for an invalid webhook url", openapi: { summary: "Update Webhook Integration", "x-access-level": "public" } do
      put "/api/v2/webhook-integrations/customer",
        params: {
          restaurant_id: restaurant.public_id,
          webhook_integration: { webhook_url: "not-a-url" }
        },
        headers: auth_headers

      expect(response).to have_http_status(:unprocessable_content)
      json = JSON.parse(response.body)
      expect(json["errors"]).to be_present
      expect(json.dig("errors", 0, "field")).to eq("webhook_url")
    end

    it "returns not found for an unknown restaurant", openapi: { summary: "Update Webhook Integration", "x-access-level": "public" } do
      put "/api/v2/webhook-integrations/customer",
        params: {
          restaurant_id: SecureRandom.uuid,
          webhook_integration: { webhook_url: "https://example.com/customer" }
        },
        headers: auth_headers

      expect(response).to have_http_status(:not_found)
      expect(JSON.parse(response.body).dig("errors", 0, "message")).to eq("Restaurant not found")
    end

    it "returns forbidden for unauthorized users", openapi: { summary: "Update Webhook Integration", "x-access-level": "public" } do
      other_user = create(:user)
      other_headers = Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, other_user)

      put "/api/v2/webhook-integrations/customer",
        params: {
          restaurant_id: restaurant.public_id,
          webhook_integration: { webhook_url: "https://example.com/customer" }
        },
        headers: other_headers

      expect(response).to have_http_status(:forbidden)
    end

    it "returns forbidden for restaurant admins" do
      put "/api/v2/webhook-integrations/customer",
        params: {
          restaurant_id: restaurant.public_id,
          webhook_integration: { webhook_url: "https://example.com/customer" }
        },
        headers: admin_headers

      expect(response).to have_http_status(:forbidden)
    end

    it "returns a structured error for an unsupported feature", openapi: { summary: "Update Webhook Integration", "x-access-level": "public" } do
      put "/api/v2/webhook-integrations/unknown-feature",
        params: {
          restaurant_id: restaurant.public_id,
          webhook_integration: { webhook_url: "https://example.com/customer" }
        },
        headers: auth_headers

      expect(response).to have_http_status(:unprocessable_content)
      expect(JSON.parse(response.body).dig("errors", 0, "field")).to eq("feature")
    end
  end
end
