# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Tables::Reservations::Extensions", type: :request do
  let(:restaurant) { create(:restaurant) }
  let!(:feature) { create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation) }
  let(:user) { create(:user) }
  let!(:restaurant_user) { create(:restaurant_user, restaurant: restaurant, user: user, role: :owner) }
  let(:customer) { create(:customer, restaurant: restaurant) }
  let(:reservation) { create(:reservation, customer: customer, end_time: Time.current + 1.hour) }
  let(:headers) do
    token, = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    { "Authorization" => "Bearer #{token}", "Accept" => "application/json" }
  end

  it "extends a reservation duration", openapi: { summary: "Extend Reservation Duration", "x-access-level": "public" } do
    initial_end_time = reservation.end_time

    post "/api/v2/tables/reservations/reservations/#{reservation.public_id}/extensions",
      params: { restaurant_id: restaurant.public_id, additional_minutes: 30 },
      headers: headers

    expect(response).to have_http_status(:ok)
    expect(reservation.reload.end_time).to eq(initial_end_time + 30.minutes)
  end
end
