# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Restaurants::CustomLabels", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }
  let!(:label) { create(:custom_label, restaurant: restaurant, label: "VIP", payload: "vip") }

  it "returns the restaurant custom labels", openapi: { summary: "List Restaurant Custom Labels", "x-access-level": "public" } do
    get "/api/v2/restaurants/#{restaurant.public_id}/custom-labels", headers: auth_headers

    expect(response).to have_http_status(:ok)
    json = JSON.parse(response.body)
    expect(json["errors"]).to be_nil
    expect(json["data"]).to include(include("label" => "VIP", "payload" => "vip"))
  end
end
