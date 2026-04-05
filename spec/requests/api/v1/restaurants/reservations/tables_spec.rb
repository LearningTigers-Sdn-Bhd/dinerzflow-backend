# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Api::V1::Restaurants::Reservations::Tables", type: :request do
  let(:restaurant) { create(:restaurant) }
  let!(:feature) { create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation) }
  let(:user) { create(:user) }
  let!(:restaurant_user) { create(:restaurant_user, restaurant: restaurant, user: user, role: :owner) }
  let(:section) { create(:section, restaurant: restaurant) }

  let(:headers) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    { 'Authorization' => "Bearer #{token}", 'Accept' => 'application/json' }
  end

  describe "GET /api/v1/restaurants/:restaurant_id/sections/:section_id/tables" do
    let!(:tables) { create_list(:table, 3, section: section) }

    it "returns all tables for the section" do
      get "/api/v1/restaurants/#{restaurant.public_id}/sections/#{section.public_id}/tables", headers: headers
      expect(response).to have_http_status(:success)
      expect(JSON.parse(response.body)['data'].size).to eq(3)
    end

    context "with date parameter" do
      let(:date) { Date.current }
      let(:table) { tables.first }
      let(:customer) { create(:customer, restaurant: restaurant) }
      let!(:reservation) { create(:reservation, customer: customer, status: :seated, start_time: Time.current) }

      before do
        create(:reservation_table, reservation: reservation, table: table)
      end

      it "returns derived status occupied for the table" do
        get "/api/v1/restaurants/#{restaurant.public_id}/sections/#{section.public_id}/tables", params: { date: date.to_s }, headers: headers
        expect(response).to have_http_status(:success)

        data = JSON.parse(response.body)['data']
        table_data = data.find { |t| t['id'] == table.id }
        expect(table_data['status']).to eq('occupied')
      end

      it "returns reserved status for lunch when only lunch reservation exists" do
        reservation.update!(
          status: :confirmed,
          start_time: Time.zone.local(date.year, date.month, date.day, 12, 30, 0),
          end_time: Time.zone.local(date.year, date.month, date.day, 13, 30, 0)
        )

        get "/api/v1/restaurants/#{restaurant.public_id}/sections/#{section.public_id}/tables",
            params: { date: date.to_s, shift: 'lunch' },
            headers: headers

        expect(response).to have_http_status(:success)
        data = JSON.parse(response.body)['data']
        table_data = data.find { |t| t['id'] == table.id }
        expect(table_data['status']).to eq('reserved')
      end

      it "returns available for dinner when only lunch reservation exists" do
        reservation.update!(
          status: :confirmed,
          start_time: Time.zone.local(date.year, date.month, date.day, 12, 30, 0),
          end_time: Time.zone.local(date.year, date.month, date.day, 13, 30, 0)
        )

        get "/api/v1/restaurants/#{restaurant.public_id}/sections/#{section.public_id}/tables",
            params: { date: date.to_s, shift: 'dinner' },
            headers: headers

        expect(response).to have_http_status(:success)
        data = JSON.parse(response.body)['data']
        table_data = data.find { |t| t['id'] == table.id }
        expect(table_data['status']).to eq('available')
      end

      it "returns unprocessable when shift is passed without date" do
        get "/api/v1/restaurants/#{restaurant.public_id}/sections/#{section.public_id}/tables",
            params: { shift: 'lunch' },
            headers: headers

        expect(response).to have_http_status(:unprocessable_content)
      end
    end
  end

  describe "POST /api/v1/restaurants/:restaurant_id/sections/:section_id/tables" do
    let(:valid_params) { { table: { table_number: "T10", capacity: 4, shape: "small" } } }

    it "creates a new table" do
      expect {
        post "/api/v1/restaurants/#{restaurant.public_id}/sections/#{section.public_id}/tables", params: valid_params, headers: headers
      }.to change(Table, :count).by(1)
      expect(response).to have_http_status(:created)
    end
  end

  describe "PATCH /api/v1/restaurants/:restaurant_id/sections/:section_id/tables/:id" do
    let(:table) { create(:table, section: section) }
    let(:update_params) { { table: { maintenance_status: true } } }

    it "updates the table" do
      patch "/api/v1/restaurants/#{restaurant.public_id}/sections/#{section.public_id}/tables/#{table.id}", params: update_params, headers: headers
      expect(response).to have_http_status(:success)
      expect(table.reload.maintenance_status).to be_truthy
    end
  end

  describe "DELETE /api/v1/restaurants/:restaurant_id/sections/:section_id/tables/:id" do
    let!(:table) { create(:table, section: section) }

    it "deletes the table" do
      expect {
        delete "/api/v1/restaurants/#{restaurant.public_id}/sections/#{section.public_id}/tables/#{table.id}", headers: headers
      }.to change(Table, :count).by(-1)
      expect(response).to have_http_status(:success)
    end

    context "with active reservation" do
      let(:customer) { create(:customer, restaurant: restaurant) }
      let!(:reservation) { create(:reservation, customer: customer, status: :confirmed) }
      before { create(:reservation_table, reservation: reservation, table: table) }

      it "denies deletion" do
        delete "/api/v1/restaurants/#{restaurant.public_id}/sections/#{section.public_id}/tables/#{table.id}", headers: headers
        expect(response).to have_http_status(:unprocessable_content)
      end
    end
  end
end
