# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Customers::Reviews", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }
  let(:customer) { create(:customer, restaurant: restaurant) }
  let!(:review) { create(:customer_review, customer: customer, message: "Amazing food") }

  it "lists customer reviews", openapi: { summary: "List Customer Reviews", "x-access-level": "public" } do
    get "/api/v2/customers/#{customer.public_id}/reviews", headers: auth_headers

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).dig("data", 0, "message")).to eq("Amazing food")
  end

  it "shows a specific customer review", openapi: { summary: "Get Customer Review", "x-access-level": "public" } do
    get "/api/v2/customers/#{customer.public_id}/reviews/#{review.id}", headers: auth_headers

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).dig("data", "id")).to eq(review.id)
  end
end
