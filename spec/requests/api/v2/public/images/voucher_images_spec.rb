# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Public::Images::VoucherImages", type: :request do
  let(:restaurant) { create(:restaurant, name: "Public Bistro") }
  let(:voucher) { create(:voucher, restaurant: restaurant, name: "Public Voucher") }
  let(:customer) { create(:customer, restaurant: restaurant, name: "Public Guest") }
  let!(:customer_voucher) { create(:customer_voucher, customer: customer, voucher: voucher) }

  describe "GET /api/v2/public/images/generate-image/:id" do
    it "returns voucher data in V2 format", openapi: { summary: "Generate Voucher Image Data", "x-access-level": "public" } do
      get "/api/v2/public/images/generate-image/#{customer_voucher.public_id}"

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["data"]["id"]).to eq(customer_voucher.public_id)
      expect(json["data"]["voucher_name"]).to eq("Public Voucher")
      expect(json["data"]["customer_name"]).to eq("Public Guest")
    end

    it "returns 404 for missing voucher" do
      get "/api/v2/public/images/generate-image/missing"
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /api/v2/public/images/generate-preview/:id" do
    it "returns preview data in V2 format", openapi: { summary: "Generate Voucher Preview Data", "x-access-level": "public" } do
      get "/api/v2/public/images/generate-preview/#{voucher.public_id}"

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["data"]["id"]).to eq(voucher.public_id)
      expect(json["data"]["voucher_name"]).to eq("Public Voucher")
      expect(json["data"]["customer_name"]).to eq("Guest Name")
    end
  end
end
