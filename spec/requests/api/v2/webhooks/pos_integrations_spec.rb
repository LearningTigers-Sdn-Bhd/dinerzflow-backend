# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Webhooks::PosIntegrations", type: :request do
  let(:restaurant) { create(:restaurant) }
  let!(:feature) do
    create(
      :restaurant_feature,
      restaurant: restaurant,
      feature: :pos_system_integration,
      config: {
        brand_name: "loyverse",
        webhooks: {
          enabled: true,
          features: {
            vouchers: { enabled: true },
            customer_sync: { enabled: true }
          }
        }
      }
    )
  end
  let(:secret) { "test_webhook_secret" }
  let(:payload) do
    {
      type: "customers.update",
      customers: [
        {
          id: "loy_123",
          name: "Loyverse User",
          email: "loy@example.com"
        }
      ]
    }.to_json
  end
  let(:signature) { OpenSSL::HMAC.hexdigest("SHA1", secret, payload) }
  let(:headers) do
    {
      "Content-Type" => "application/json",
      "X-Loyverse-Signature" => signature
    }
  end

  before do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("LOYVERSE_WEBHOOK_SECRET").and_return(secret)
  end

  describe "POST /api/v2/webhooks/pos-integrations/:brand/:restaurant_public_id" do
    it "processes a valid Loyverse webhook" do
      expect(PosIntegrations::ProcessWebhookJob).to receive(:perform_later).with(
        restaurant.id, "loyverse", "customers.update", hash_including("id" => "loy_123")
      )

      post "/api/v2/webhooks/pos-integrations/loyverse/#{restaurant.public_id}", params: payload, headers: headers

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["data"]["message"]).to eq("1 event(s) queued for processing")
    end

    it "returns unauthorized for an invalid signature" do
      headers["X-Loyverse-Signature"] = "wrong_signature"

      post "/api/v2/webhooks/pos-integrations/loyverse/#{restaurant.public_id}", params: payload, headers: headers

      expect(response).to have_http_status(:unauthorized)
    end

    it "returns not_found for an invalid restaurant public_id" do
      post "/api/v2/webhooks/pos-integrations/loyverse/invalid-id", params: payload, headers: headers

      expect(response).to have_http_status(:not_found)
    end

    it "ignores unhandled event types" do
      unhandled_payload = { type: "other.event", data: {} }.to_json
      unhandled_signature = OpenSSL::HMAC.hexdigest("SHA1", secret, unhandled_payload)

      expect(PosIntegrations::ProcessWebhookJob).not_to receive(:perform_later)

      post "/api/v2/webhooks/pos-integrations/loyverse/#{restaurant.public_id}",
           params: unhandled_payload,
           headers: headers.merge("X-Loyverse-Signature" => unhandled_signature)

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["data"]["message"]).to eq("0 event(s) queued for processing")
    end
  end
end
