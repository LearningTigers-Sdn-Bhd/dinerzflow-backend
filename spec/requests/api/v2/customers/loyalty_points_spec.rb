# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Customers::LoyaltyPoints", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }
  let(:customer) { create(:customer, restaurant: restaurant) }
  let!(:summary) do
    customer.customer_loyalty_point.tap do |loyalty_summary|
      loyalty_summary.update!(current_points: 50, lifetime_earned_points: 80)
    end
  end
  let!(:transaction) { create(:customer_loyalty_point_transaction, customer: customer, points: 10, note: "Welcome bonus") }

  it "returns summary and transactions", openapi: { summary: "Get Customer Loyalty Points", "x-access-level": "public" } do
    get "/api/v2/customers/#{customer.public_id}/loyalty-points", headers: auth_headers

    expect(response).to have_http_status(:ok)
    json = JSON.parse(response.body)
    expect(json.dig("data", "summary", "current_points")).to eq(50)
    expect(json.dig("data", "transactions", 0, "points")).to eq(10)
  end
end
