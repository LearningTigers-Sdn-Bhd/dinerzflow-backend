# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Api::V1::Restaurants::Reservations::Reservations", type: :request do
  let(:restaurant) { create(:restaurant) }
  let!(:feature) { create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation) }
  let(:user) { create(:user) }
  let!(:restaurant_user) { create(:restaurant_user, restaurant: restaurant, user: user, role: :owner) }
  let(:section) { create(:section, restaurant: restaurant) }
  let(:table) { create(:table, section: section) }
  let(:customer) { create(:customer, restaurant: restaurant) }

  let(:headers) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    { 'Authorization' => "Bearer #{token}", 'Accept' => 'application/json' }
  end

  describe "GET /api/v1/restaurants/:restaurant_id/reservations" do
    let!(:reservations) { create_list(:reservation, 3, customer: customer) }

    it "returns all reservations for the restaurant" do
      get "/api/v1/restaurants/#{restaurant.public_id}/reservations", headers: headers
      expect(response).to have_http_status(:success)
      expect(JSON.parse(response.body)['data'].size).to eq(3)
    end

    context "with filters" do
      it "filters by date" do
        get "/api/v1/restaurants/#{restaurant.public_id}/reservations", params: { date: Date.current.to_s }, headers: headers
        # Factory defaults to Time.current + 1 day, so this should be 0 if filtered strictly
        expect(JSON.parse(response.body)['data'].size).to eq(0)
      end

      it "filters by lunch shift" do
        lunch_start = Time.zone.local(Date.current.year, Date.current.month, Date.current.day, 12, 0, 0)
        lunch_end = Time.zone.local(Date.current.year, Date.current.month, Date.current.day, 13, 30, 0)
        create(:reservation, customer: customer, start_time: lunch_start, end_time: lunch_end, status: :confirmed)
        create(:reservation, customer: customer,
                             start_time: Time.zone.local(Date.current.year, Date.current.month, Date.current.day, 19, 0, 0),
                             end_time: Time.zone.local(Date.current.year, Date.current.month, Date.current.day, 20, 30, 0),
                             status: :confirmed)

        get "/api/v1/restaurants/#{restaurant.public_id}/reservations",
            params: { date: Date.current.to_s, shift: 'lunch' },
            headers: headers

        expect(response).to have_http_status(:success)
        expect(JSON.parse(response.body)['data'].size).to eq(1)
      end

      it "filters by dinner shift" do
        create(:reservation, customer: customer,
                             start_time: Time.zone.local(Date.current.year, Date.current.month, Date.current.day, 12, 0, 0),
                             end_time: Time.zone.local(Date.current.year, Date.current.month, Date.current.day, 13, 30, 0),
                             status: :confirmed)
        dinner_start = Time.zone.local(Date.current.year, Date.current.month, Date.current.day, 19, 0, 0)
        dinner_end = Time.zone.local(Date.current.year, Date.current.month, Date.current.day, 20, 30, 0)
        create(:reservation, customer: customer, start_time: dinner_start, end_time: dinner_end, status: :confirmed)

        get "/api/v1/restaurants/#{restaurant.public_id}/reservations",
            params: { date: Date.current.to_s, shift: 'dinner' },
            headers: headers

        expect(response).to have_http_status(:success)
        expect(JSON.parse(response.body)['data'].size).to eq(1)
      end

      it "returns unprocessable when shift is passed without date" do
        get "/api/v1/restaurants/#{restaurant.public_id}/reservations", params: { shift: 'lunch' }, headers: headers

        expect(response).to have_http_status(:unprocessable_content)
      end

      it "uses restaurant timezone for business-day date filtering" do
        singapore_restaurant = create(:restaurant, :singapore_timezone)
        create(:restaurant_feature, restaurant: singapore_restaurant, feature: :table_reservation)
        create(:restaurant_user, restaurant: singapore_restaurant, user: user, role: :owner)
        singapore_customer = create(:customer, restaurant: singapore_restaurant)

        # 2026-04-09 17:30 UTC => 2026-04-10 01:30 in Asia/Singapore
        create(
          :reservation,
          customer: singapore_customer,
          start_time: Time.utc(2026, 4, 9, 17, 30, 0),
          end_time: Time.utc(2026, 4, 9, 18, 30, 0),
          status: :confirmed
        )

        get "/api/v1/restaurants/#{singapore_restaurant.public_id}/reservations",
            params: { date: '2026-04-10' },
            headers: headers

        expect(response).to have_http_status(:success)
        expect(JSON.parse(response.body)['data'].size).to eq(1)
      end

      it "does not leak timezone between restaurant-scoped requests" do
        singapore_restaurant = create(:restaurant, :singapore_timezone)
        utc_restaurant = create(:restaurant, :utc_timezone)

        create(:restaurant_feature, restaurant: singapore_restaurant, feature: :table_reservation)
        create(:restaurant_feature, restaurant: utc_restaurant, feature: :table_reservation)

        create(:restaurant_user, restaurant: singapore_restaurant, user: user, role: :owner)
        create(:restaurant_user, restaurant: utc_restaurant, user: user, role: :owner)

        singapore_customer = create(:customer, restaurant: singapore_restaurant)
        utc_customer = create(:customer, restaurant: utc_restaurant)

        # This instant is 2026-04-10 in Singapore, but 2026-04-09 in UTC.
        instant = Time.utc(2026, 4, 9, 17, 30, 0)

        create(
          :reservation,
          customer: singapore_customer,
          start_time: instant,
          end_time: instant + 1.hour,
          status: :confirmed
        )

        create(
          :reservation,
          customer: utc_customer,
          start_time: instant,
          end_time: instant + 1.hour,
          status: :confirmed
        )

        get "/api/v1/restaurants/#{singapore_restaurant.public_id}/reservations",
            params: { date: '2026-04-10' },
            headers: headers

        expect(response).to have_http_status(:success)
        expect(JSON.parse(response.body)['data'].size).to eq(1)

        get "/api/v1/restaurants/#{utc_restaurant.public_id}/reservations",
            params: { date: '2026-04-10' },
            headers: headers

        expect(response).to have_http_status(:success)
        expect(JSON.parse(response.body)['data'].size).to eq(0)
      end
    end
  end

  describe "POST /api/v1/restaurants/:restaurant_id/reservations" do
    let(:reservation_created_points) { Customers::LoyaltyPointsService::RESERVATION_CREATED_POINTS }

    let(:valid_params) do
      {
        reservation: {
          customer_id: customer.public_id,
          party_size: 2,
          start_time: (Time.current + 1.hour).iso8601,
          end_time: (Time.current + 3.hours).iso8601,
          status: "pending"
        },
        table_ids: [ table.id ]
      }
    end

    it "creates a new reservation and assigns tables" do
      customer

      expect {
        post "/api/v1/restaurants/#{restaurant.public_id}/reservations", params: valid_params, headers: headers
      }.to change(Reservation, :count).by(1)
        .and change(CustomerLoyaltyPointTransaction, :count).by(reservation_created_points.positive? ? 1 : 0)
      expect(response).to have_http_status(:created)

      reservation = Reservation.last
      expect(reservation.tables).to include(table)
       expect(customer.reload.customer_loyalty_point.current_points).to eq(5 + reservation_created_points)

       if reservation_created_points.positive?
         expect(customer.customer_loyalty_point_transactions.last.metadata).to include('event' => 'reservation_created')
       end
    end

    it "rejects naive datetime without timezone offset" do
      invalid_params = valid_params.deep_dup
      invalid_params[:reservation][:start_time] = "2026-04-03T12:30:00"

      expect {
        post "/api/v1/restaurants/#{restaurant.public_id}/reservations", params: invalid_params, headers: headers
      }.not_to change(Reservation, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(JSON.parse(response.body)["message"]).to include("reservation[start_time] must be ISO8601 with timezone offset")
    end
  end

  describe "PATCH /api/v1/restaurants/:restaurant_id/reservations/:id" do
    let(:reservation_seated_points) { Customers::LoyaltyPointsService::RESERVATION_SEATED_POINTS }
    let(:reservation) { create(:reservation, customer: customer) }
    let(:update_params) { { reservation: { status: "seated" } } }

    it "updates the reservation status" do
      reservation

      expect {
        patch "/api/v1/restaurants/#{restaurant.public_id}/reservations/#{reservation.id}", params: update_params, headers: headers
      }.to change(CustomerLoyaltyPointTransaction, :count).by(reservation_seated_points.positive? ? 1 : 0)

      expect(response).to have_http_status(:success)
      expect(reservation.reload.status).to eq("seated")
      expect(customer.reload.customer_loyalty_point.current_points).to eq(5 + reservation_seated_points)

      if reservation_seated_points.positive?
        expect(customer.customer_loyalty_point_transactions.last.metadata).to include('event' => 'reservation_seated')
      end
    end

    it "does not award seated points twice" do
      patch "/api/v1/restaurants/#{restaurant.public_id}/reservations/#{reservation.id}", params: update_params, headers: headers
      expect(response).to have_http_status(:success)

      expect {
        patch "/api/v1/restaurants/#{restaurant.public_id}/reservations/#{reservation.id}", params: { reservation: { notes: 'Window seat' } }, headers: headers
      }.not_to change(CustomerLoyaltyPointTransaction, :count)

      expect(reservation.reload.status).to eq('seated')
      expect(customer.reload.customer_loyalty_point.current_points).to eq(5 + reservation_seated_points)
    end
  end

  describe "PATCH /api/v1/restaurants/:restaurant_id/reservations/:id/extend_duration" do
    let(:reservation) { create(:reservation, customer: customer, end_time: Time.current + 1.hour) }

    it "extends the reservation duration" do
      initial_end_time = reservation.end_time
      patch "/api/v1/restaurants/#{restaurant.public_id}/reservations/#{reservation.id}/extend_duration",
            params: { additional_minutes: 30 },
            headers: headers

      expect(response).to have_http_status(:success)
      expect(reservation.reload.end_time).to eq(initial_end_time + 30.minutes)
    end

    it "returns error for invalid minutes" do
      patch "/api/v1/restaurants/#{restaurant.public_id}/reservations/#{reservation.id}/extend_duration",
            params: { additional_minutes: -10 },
            headers: headers

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "DELETE /api/v1/restaurants/:restaurant_id/reservations/:id" do
    let!(:reservation) { create(:reservation, customer: customer, status: :confirmed) }

    it "cancels the reservation (sets status to cancelled)" do
      delete "/api/v1/restaurants/#{restaurant.public_id}/reservations/#{reservation.id}", headers: headers
      expect(response).to have_http_status(:success)
      expect(reservation.reload.status).to eq("cancelled")
    end

    context "when user is staff (member)" do
      before { restaurant_user.update(role: :member) }

      it "denies cancellation" do
        delete "/api/v1/restaurants/#{restaurant.public_id}/reservations/#{reservation.id}", headers: headers
        expect(response).to have_http_status(:forbidden)
      end
    end
  end
end
