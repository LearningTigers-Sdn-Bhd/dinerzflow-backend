# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Api::V1::Webhooks", type: :request do
  let(:restaurant) { create(:restaurant) }
  let(:restaurant_public_id) { restaurant.public_id }
  let(:phone) { '1234567890' }

  describe "Onboarding Webhooks" do
    describe "POST /api/v1/webhooks/onboarding/validate_customer" do
      it "returns exists true if customer exists" do
        create(:customer, restaurant: restaurant, phone: phone)
        post "/api/v1/webhooks/onboarding/validate_customer", params: { restaurant_public_id: restaurant_public_id, phone: phone }
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['exists']).to eq(true)
      end

      it "returns exists false if customer does not exist" do
        post "/api/v1/webhooks/onboarding/validate_customer", params: { restaurant_public_id: restaurant_public_id, phone: '9999999999' }
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['exists']).to eq(false)
      end
    end
  end

  describe "Voucher Webhooks" do
    let!(:voucher) { create(:voucher, restaurant: restaurant, code: 'TESTVOUCHER') }

    describe "POST /api/v1/webhooks/vouchers/auto_distribute" do
      it "distributes a voucher" do
        post "/api/v1/webhooks/vouchers/auto_distribute",
             params: { restaurant_public_id: restaurant_public_id, phone: phone, voucher_code: voucher.code }
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['success']).to be true
      end
    end

    describe "POST /api/v1/webhooks/vouchers/auto_distribute_all" do
      it "distributes all vouchers" do
        post "/api/v1/webhooks/vouchers/auto_distribute_all",
             params: { restaurant_public_id: restaurant_public_id, phone: phone }
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['public_ids']).to be_an(Array)
      end
    end

    describe "POST /api/v1/webhooks/vouchers/bulk_distribute" do
      it "distributes multiple vouchers" do
        post "/api/v1/webhooks/vouchers/bulk_distribute",
             params: {
               restaurant_public_id: restaurant_public_id,
               phone: phone,
               voucher_codes: [voucher.code]
             }
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['success']).to be true
        expect(JSON.parse(response.body)['distributed_count']).to eq(1)
      end
    end

    describe "POST /api/v1/webhooks/vouchers/fetch_customer_vouchers" do
      it "fetches customer vouchers" do
        customer = create(:customer, restaurant: restaurant, phone: phone)
        create(:customer_voucher, customer: customer, voucher: voucher)
        post "/api/v1/webhooks/vouchers/fetch_customer_vouchers",
            params: { restaurant_public_id: restaurant_public_id, phone: phone }
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['vouchers']).not_to be_empty
      end
    end
  end

  describe "Reservation Webhooks" do
    before do
      # Create necessary features and config for auto reservation
      create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation)
    end

    describe "POST /api/v1/webhooks/reservations/book_init" do
      it "checks if customer exists" do
        create(:customer, restaurant: restaurant, phone: phone)
        post "/api/v1/webhooks/reservations/book_init", params: { restaurant_public_id: restaurant_public_id, phone: phone }
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['exists']).to eq(true)
      end
    end

    describe "POST /api/v1/webhooks/reservations/fetch" do
      it "fetches active reservations" do
        post "/api/v1/webhooks/reservations/fetch", params: { restaurant_public_id: restaurant_public_id, phone: phone }
        expect(response).to have_http_status(:ok)
      end
    end

    # auto_book, fetch, cancel can be added similarly
  end
end
