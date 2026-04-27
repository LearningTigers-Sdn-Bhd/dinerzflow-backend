# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Tables::Management::ReservationSettings", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }

  it "returns the table reservation config", openapi: { summary: "Get Reservation Settings", "x-access-level": "public" } do
    create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation, config: { "open_hour" => "10:00" })

    get "/api/v2/tables/management/reservation-settings", params: { restaurant_id: restaurant.public_id }, headers: auth_headers

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).dig("data", "open_hour")).to eq("10:00")
  end

  it "updates the table reservation config", openapi: { summary: "Update Reservation Settings", "x-access-level": "public" } do
    patch "/api/v2/tables/management/reservation-settings",
      params: { restaurant_id: restaurant.public_id, config: { open_hour: "11:00" } },
      headers: auth_headers

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).dig("data", "open_hour")).to eq("11:00")
  end
end
