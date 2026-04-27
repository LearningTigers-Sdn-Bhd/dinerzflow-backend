# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Vouchers::Analytics", type: :request do
  let(:user) { create(:user, role: :member) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }
  let!(:membership) { create(:restaurant_user, user: user, restaurant: restaurant, role: :admin) }
  let!(:voucher) { create(:voucher, restaurant: restaurant) }
  let!(:customer) { create(:customer, restaurant: restaurant) }
  let!(:customer_voucher) { create(:customer_voucher, customer: customer, voucher: voucher) }
  let!(:redemption) { create(:customer_voucher_redemption, customer_voucher: customer_voucher, redeemed_at: Time.current) }

  it "returns analytics for the authorized scope", openapi: { summary: "Get Voucher Analytics", "x-access-level": "public" } do
    get "/api/v2/vouchers/analytics", params: { restaurant_id: restaurant.public_id, period: 7 }, headers: auth_headers

    expect(response).to have_http_status(:ok)
    json = JSON.parse(response.body)
    expect(json["data"]).to include("summary", "top_vouchers", "recent_activity", "redemption_trends")
  end
end
