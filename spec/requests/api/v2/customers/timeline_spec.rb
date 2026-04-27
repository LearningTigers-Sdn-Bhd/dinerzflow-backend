# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Customers::Timeline", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }
  let(:customer) { create(:customer, restaurant: restaurant) }
  let!(:log) { create(:customer_log, customer: customer, action_name: "visited") }

  it "lists customer timeline entries", openapi: { summary: "List Customer Timeline", "x-access-level": "public" } do
    get "/api/v2/customers/#{customer.public_id}/timeline", headers: auth_headers

    expect(response).to have_http_status(:ok)
    json = JSON.parse(response.body)
    expect(json["meta"]).to include("current_page", "total_pages")
    expect(json.dig("data", 0, "action_name")).to eq("visited")
  end

  it "creates a timeline entry", openapi: { summary: "Create Customer Timeline Entry", "x-access-level": "public" } do
    post "/api/v2/customers/#{customer.public_id}/timeline",
      params: { action_name: "called", action_description: "Customer called support" },
      headers: auth_headers

    expect(response).to have_http_status(:created)
    expect(JSON.parse(response.body).dig("data", "action_name")).to eq("called")
  end
end
