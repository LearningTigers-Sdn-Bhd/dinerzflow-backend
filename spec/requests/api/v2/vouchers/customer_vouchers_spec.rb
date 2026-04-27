# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Vouchers::CustomerVouchers", type: :request do
  let(:user) { create(:user, role: :member) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }
  let!(:membership) { create(:restaurant_user, user: user, restaurant: restaurant, role: :admin) }
  let!(:voucher) { create(:voucher, restaurant: restaurant) }
  let!(:customer) { create(:customer, restaurant: restaurant) }

  it "returns redeemable customer vouchers", openapi: { summary: "List Customer Vouchers", "x-access-level": "public" } do
    create(:customer_voucher, customer: customer, voucher: voucher)

    get "/api/v2/vouchers/customer-vouchers",
      params: { restaurant_id: restaurant.public_id, customer_public_id: customer.public_id },
      headers: auth_headers

    expect(response).to have_http_status(:ok)
    json = JSON.parse(response.body)
    expect(json.dig("data", "customer", "public_id")).to eq(customer.public_id)
    expect(json.dig("data", "vouchers").first["voucher_id"]).to eq(voucher.public_id)
  end
end
