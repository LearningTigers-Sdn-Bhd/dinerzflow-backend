# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Vouchers::OwnershipChecks", type: :request do
  let(:user) { create(:user, role: :member) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }
  let!(:membership) { create(:restaurant_user, user: user, restaurant: restaurant, role: :admin) }
  let!(:voucher) { create(:voucher, restaurant: restaurant, code: "V1") }
  let!(:customer) { create(:customer, restaurant: restaurant) }

  it "returns ownership by customer public_id", openapi: { summary: "Check Voucher Ownership", "x-access-level": "public" } do
    create(:customer_voucher, customer: customer, voucher: voucher)

    get "/api/v2/vouchers/ownership-checks",
      params: { restaurant_id: restaurant.public_id, voucher_ids: [ voucher.public_id ] },
      headers: auth_headers

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).dig("data", "ownership", customer.public_id)).to contain_exactly(voucher.code)
  end
end
