# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Tables::Reservations::Availability", type: :request do
  let(:restaurant) { create(:restaurant) }
  let!(:feature) { create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation) }
  let(:user) { create(:user) }
  let!(:restaurant_user) { create(:restaurant_user, restaurant: restaurant, user: user, role: :owner) }
  let!(:section) { create(:section, restaurant: restaurant) }
  let!(:table) { create(:table, section: section, capacity: 4) }
  let(:headers) do
    token, = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    { "Authorization" => "Bearer #{token}", "Accept" => "application/json" }
  end

  it "returns available table ids", openapi: { summary: "Check Table Availability", "x-access-level": "public" } do
    get "/api/v2/tables/reservations/availability",
      params: { restaurant_id: restaurant.public_id, date: 1.day.from_now.to_date.to_s, shift: "lunch", time: "12:00", party_size: 2 },
      headers: headers

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).dig("data", "table_ids")).to include(table.id)
  end
end
