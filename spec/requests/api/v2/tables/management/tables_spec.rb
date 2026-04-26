# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Tables::Management::Tables", type: :request do
  let(:restaurant) { create(:restaurant) }
  let!(:feature) { create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation) }
  let(:user) { create(:user) }
  let!(:restaurant_user) { create(:restaurant_user, restaurant: restaurant, user: user, role: :owner) }
  let(:section) { create(:section, restaurant: restaurant) }
  let(:headers) do
    token, = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    { "Authorization" => "Bearer #{token}", "Accept" => "application/json" }
  end

  it "lists tables by restaurant and section public_id", openapi: { summary: "List Restaurant Tables", "x-access-level": "public" } do
    create_list(:table, 2, section: section)

    get "/api/v2/tables/management/tables", params: { restaurant_id: restaurant.public_id, section_id: section.public_id }, headers: headers

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)["data"].size).to eq(2)
  end

  it "returns derived status when date is provided", openapi: { summary: "List Restaurant Tables", "x-access-level": "public" } do
    table = create(:table, section: section)
    customer = create(:customer, restaurant: restaurant)
    reservation = create(:reservation, customer: customer, status: :seated, start_time: Time.current)
    create(:reservation_table, reservation: reservation, table: table)

    get "/api/v2/tables/management/tables", params: { restaurant_id: restaurant.public_id, section_id: section.public_id, date: Date.current.to_s }, headers: headers

    expect(response).to have_http_status(:ok)
    row = JSON.parse(response.body)["data"].find { |item| item["id"] == table.id }
    expect(row["status"]).to eq("occupied")
  end

  it "returns table statuses when filtering by shift", openapi: { summary: "List Restaurant Tables", "x-access-level": "public" } do
    table = create(:table, section: section)

    get "/api/v2/tables/management/tables",
      params: {
        restaurant_id: restaurant.public_id,
        section_id: section.public_id,
        date: Date.current.to_s,
        shift: "lunch"
      },
      headers: headers

    expect(response).to have_http_status(:ok)
    row = JSON.parse(response.body)["data"].find { |item| item["id"] == table.id }
    expect(row["status"]).to eq("available")
  end

  it "creates a table using section public_id", openapi: { summary: "Create Restaurant Table", "x-access-level": "public" } do
    post "/api/v2/tables/management/tables",
      params: { restaurant_id: restaurant.public_id, section_id: section.public_id, table_number: "T10", capacity: 4, shape: "small" },
      headers: headers

    expect(response).to have_http_status(:created)
    expect(JSON.parse(response.body).dig("data", "table_number")).to eq("T10")
  end

  it "updates a table by numeric id", openapi: { summary: "Update Restaurant Table", "x-access-level": "public" } do
    table = create(:table, section: section)

    patch "/api/v2/tables/management/tables/#{table.id}",
      params: { restaurant_id: restaurant.public_id, maintenance_status: true },
      headers: headers

    expect(response).to have_http_status(:ok)
    expect(table.reload.maintenance_status).to eq(true)
  end

  it "rejects deletion when the table has active reservations", openapi: { summary: "Delete Restaurant Table", description: "Validation: Cannot delete table with active reservations", "x-access-level": "public" } do
    table = create(:table, section: section)
    customer = create(:customer, restaurant: restaurant)
    reservation = create(:reservation, customer: customer, status: :confirmed)
    create(:reservation_table, reservation: reservation, table: table)

    delete "/api/v2/tables/management/tables/#{table.id}", params: { restaurant_id: restaurant.public_id }, headers: headers

    expect(response).to have_http_status(:unprocessable_content)
  end
end
