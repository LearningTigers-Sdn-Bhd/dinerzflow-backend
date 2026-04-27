# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Webhooks::Reservations", type: :request do
  let(:user) { create(:user) }
  let(:api_key) { create(:api_key, user: user) }
  let(:restaurant) { create(:restaurant) }
  let!(:restaurant_user) { create(:restaurant_user, restaurant: restaurant, user: user, role: :owner) }
  let(:headers) { { "Authorization" => "Bearer #{api_key.raw_token}" } }
  let(:customer) { create(:customer, restaurant: restaurant, phone: "1234567890", name: "Jane Doe") }
  let!(:feature) { create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation, is_enabled: true) }
  let!(:section) { create(:section, restaurant: restaurant) }
  let!(:table) { create(:table, section: section, capacity: 4) }

  describe "POST /api/v2/webhooks/reservations/reserve-table" do
    it "creates a reservation for an existing customer with a flat payload", openapi: { summary: "Reserve Table (Webhook)", tags: [ "Webhooks" ], "x-access-level": "public" } do
      post "/api/v2/webhooks/reservations/reserve-table",
        params: {
          restaurant_id: restaurant.public_id,
          phone: customer.phone,
          party_size: 2,
          date: 1.day.from_now.to_date.to_s,
          shift: "lunch",
          preferred_time: "12:00"
        },
        headers: headers

      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json.dig("data", "reservation", "id")).to be_present
      expect(Reservation.find_by(public_id: json.dig("data", "reservation", "id"))).to be_present
    end

    it "fails when phone does not match an existing customer", openapi: { summary: "Reserve Table (Webhook)", tags: [ "Webhooks" ], "x-access-level": "public", description: "Error: Customer not found" } do
      post "/api/v2/webhooks/reservations/reserve-table",
        params: { restaurant_id: restaurant.public_id, phone: "missing", party_size: 2, date: 1.day.from_now.to_date.to_s, shift: "lunch" },
        headers: headers

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /api/v2/webhooks/reservations" do
    it "returns active reservations by phone", openapi: { summary: "List Active Reservations (Webhook)", tags: [ "Webhooks" ], "x-access-level": "public" } do
      reservation = create(:reservation, customer: customer)

      get "/api/v2/webhooks/reservations",
        params: { restaurant_id: restaurant.public_id, phone: customer.phone },
        headers: headers

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).dig("data", 0, "id")).to eq(reservation.public_id)
    end
  end

  describe "POST /api/v2/webhooks/reservations/cancel-table" do
    it "cancels a reservation by reservation public_id", openapi: { summary: "Cancel Reservation (Webhook)", tags: [ "Webhooks" ], "x-access-level": "public" } do
      reservation = create(:reservation, customer: customer)

      post "/api/v2/webhooks/reservations/cancel-table",
        params: { restaurant_id: restaurant.public_id, reservation_id: reservation.public_id },
        headers: headers

      expect(response).to have_http_status(:ok)
      expect(reservation.reload.status).to eq("cancelled")
    end
  end
end
