# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Vouchers::VerificationAndRedemptions", type: :request do
  let(:user) { create(:user, role: :member) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }
  let!(:membership) { create(:restaurant_user, user: user, restaurant: restaurant, role: :admin) }
  let!(:voucher) { create(:voucher, restaurant: restaurant, max_redemption: 2) }
  let!(:customer) { create(:customer, restaurant: restaurant, name: "John Doe") }
  let!(:customer_voucher) { create(:customer_voucher, customer: customer, voucher: voucher, code: "TEST1234") }

  describe "GET /api/v2/vouchers/verify" do
    it "verifies an accessible customer voucher", openapi: { summary: "Verify Voucher", "x-access-level": "public" } do
      get "/api/v2/vouchers/verify", params: { query: customer_voucher.public_id }, headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json.dig("data", "customer", "name")).to eq("John Doe")
      expect(json.dig("data", "restaurant", "public_id")).to eq(restaurant.public_id)
    end
  end

  describe "POST /api/v2/vouchers/:id/redemptions" do
    it "creates a redemption for a customer voucher", openapi: { summary: "Redeem Voucher", "x-access-level": "public" } do
      expect do
        post "/api/v2/vouchers/#{customer_voucher.public_id}/redemptions",
          params: { original_amount: 100.0, final_amount: 90.0, discounted_amount: 10.0 },
          headers: auth_headers
      end.to change(CustomerVoucherRedemption, :count).by(1)

      expect(response).to have_http_status(:created)
      expect(JSON.parse(response.body).dig("data", "customer_voucher_id")).to eq(customer_voucher.public_id)
    end
  end
end
