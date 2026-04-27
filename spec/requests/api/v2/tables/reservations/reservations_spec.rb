# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Tables::Reservations::Reservations", type: :request do
  let(:restaurant) { create(:restaurant) }
  let!(:feature) { create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation) }
  let(:user) { create(:user) }
  let!(:restaurant_user) { create(:restaurant_user, restaurant: restaurant, user: user, role: :owner) }
  let(:section) { create(:section, restaurant: restaurant) }
  let(:table) { create(:table, section: section) }
  let(:customer) { create(:customer, restaurant: restaurant) }
  let(:headers) do
    token, = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    { "Authorization" => "Bearer #{token}", "Accept" => "application/json" }
  end

  it "lists reservations filtered by restaurant public_id", openapi: { summary: "List Reservations", "x-access-level": "public" } do
    create_list(:reservation, 2, customer: customer)

    get "/api/v2/tables/reservations/reservations", params: { restaurant_id: restaurant.public_id }, headers: headers

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)["data"].size).to eq(2)
  end

  it "shows a reservation by public_id", openapi: { summary: "Get Reservation", "x-access-level": "public" } do
    reservation = create(:reservation, customer: customer)

    get "/api/v2/tables/reservations/reservations/#{reservation.public_id}", params: { restaurant_id: restaurant.public_id }, headers: headers

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).dig("data", "id")).to eq(reservation.public_id)
  end

  it "creates a reservation with numeric table_ids and customer public_id", openapi: { summary: "Create Reservation", "x-access-level": "public" } do
    post "/api/v2/tables/reservations/reservations",
      params: {
        restaurant_id: restaurant.public_id,
        customer_id: customer.public_id,
        party_size: 2,
        start_time: (Time.current + 1.hour).iso8601,
        status: "pending",
        table_ids: [ table.id ]
      },
      headers: headers

    expect(response).to have_http_status(:created)
    reservation = Reservation.find_by(public_id: JSON.parse(response.body).dig("data", "id"))
    expect(reservation.tables).to include(table)
  end

  it "updates a reservation", openapi: { summary: "Update Reservation", "x-access-level": "public" } do
    reservation = create(:reservation, customer: customer)

    patch "/api/v2/tables/reservations/reservations/#{reservation.public_id}",
      params: { restaurant_id: restaurant.public_id, notes: "Window seat" },
      headers: headers

    expect(response).to have_http_status(:ok)
    expect(reservation.reload.notes).to eq("Window seat")
  end

  it "updates reservation workflow status through the status endpoint", openapi: { summary: "Update Reservation Status", "x-access-level": "public" } do
    reservation = create(:reservation, customer: customer, status: :confirmed)

    patch "/api/v2/tables/reservations/reservations/#{reservation.public_id}/status",
      params: { restaurant_id: restaurant.public_id, status: "seated" },
      headers: headers

    expect(response).to have_http_status(:ok)
    expect(reservation.reload.status).to eq("seated")
  end

  it "requires date when shift is provided", openapi: { summary: "List Reservations", description: "Validation: date is required when shift is provided", "x-access-level": "public" } do
    get "/api/v2/tables/reservations/reservations", params: { restaurant_id: restaurant.public_id, shift: "lunch" }, headers: headers

    expect(response).to have_http_status(:unprocessable_content)
  end

  it "lists reservations filtered by date, section, and shift", openapi: { summary: "List Reservations", "x-access-level": "public" } do
    reservation = create(
      :reservation,
      customer: customer,
      start_time: Time.zone.parse("#{Date.current} 12:00"),
      end_time: Time.zone.parse("#{Date.current} 13:00")
    )
    create(:reservation_table, reservation: reservation, table: table)

    get "/api/v2/tables/reservations/reservations",
      params: {
        restaurant_id: restaurant.public_id,
        date: Date.current.to_s,
        section_id: section.public_id,
        shift: "lunch"
      },
      headers: headers

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)["data"].pluck("id")).to include(reservation.public_id)
  end
end
