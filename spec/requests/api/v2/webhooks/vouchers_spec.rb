# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Webhooks::Vouchers", type: :request do
  let(:user) { create(:user) }
  let(:api_key) { create(:api_key, user: user) }
  let(:restaurant) { create(:restaurant) }
  let!(:restaurant_user) { create(:restaurant_user, restaurant: restaurant, user: user, role: :owner) }
  let(:headers) { { "Authorization" => "Bearer #{api_key.raw_token}" } }
  let(:customer) { create(:customer, restaurant: restaurant, phone: "1234567890") }
  let(:voucher) { create(:voucher, restaurant: restaurant, code: "TESTVOUCHER") }

  describe "POST /api/v2/webhooks/vouchers/distribute" do
    it "distributes vouchers for an existing customer only", openapi: { summary: "Distribute Vouchers (Webhook)", tags: [ "Webhooks" ], "x-access-level": "public" } do
      expect do
        post "/api/v2/webhooks/vouchers/distribute",
          params: { restaurant_id: restaurant.public_id, phone: customer.phone, voucher_codes: [ voucher.code ] },
          headers: headers
      end.to change(CustomerVoucher, :count).by(1)

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).dig("data", "customer_vouchers", 0, "public_id")).to be_present
    end

    it "rejects profile fields on the webhook", openapi: { summary: "Distribute Vouchers (Webhook)", tags: [ "Webhooks" ], "x-access-level": "public" } do
      post "/api/v2/webhooks/vouchers/distribute",
        params: { restaurant_id: restaurant.public_id, phone: customer.phone, name: "John", voucher_codes: [ voucher.code ] },
        headers: headers

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "GET /api/v2/webhooks/vouchers/customer-vouchers" do
    it "returns customer vouchers by restaurant_id and phone", openapi: { summary: "List Customer Vouchers (Webhook)", tags: [ "Webhooks" ], "x-access-level": "public" } do
      assigned = create(:customer_voucher, customer: customer, voucher: voucher)

      get "/api/v2/webhooks/vouchers/customer-vouchers",
        params: { restaurant_id: restaurant.public_id, phone: customer.phone },
        headers: headers

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).dig("data", "customer_vouchers", 0, "public_id")).to eq(assigned.public_id)
    end
  end

  describe "GET /api/v2/webhooks/vouchers/batch-claim" do
    it "claims a batch without explicit restaurant_id", openapi: { summary: "Claim Voucher Batch (Webhook)", tags: [ "Webhooks" ], "x-access-level": "public" } do
      customer_voucher = create(:customer_voucher, customer: customer, voucher: voucher)
      batch = create(:voucher_batch, restaurant: restaurant, scope: "selective", event_message: "festives")
      batch.vouchers << voucher
      batch.customers << customer

      get "/api/v2/webhooks/vouchers/batch-claim",
        params: { batch_id: batch.public_id, phone: customer.phone },
        headers: headers

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).dig("data", "customer_vouchers")).to include(include("public_id" => customer_voucher.public_id))
    end
  end
end
