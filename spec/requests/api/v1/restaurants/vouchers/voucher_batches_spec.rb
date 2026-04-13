# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V1::Restaurants::Vouchers::VoucherBatches", type: :request do
  let(:user) { create(:user, :admin) }
  let(:restaurant) { create(:restaurant) }
  let!(:assignment) { create(:restaurant_user, user: user, restaurant: restaurant, role: :owner) }
  let!(:batch) { create(:voucher_batch, restaurant: restaurant, scope: "selective", event_message: "Test Message") }
  let(:headers) { Devise::JWT::TestHelpers.auth_headers({}, user) }

  describe "GET /api/v1/restaurants/:restaurant_id/vouchers/voucher_batches" do
    it "returns a list of voucher batches" do
      get api_v1_restaurant_voucher_batches_path(restaurant.public_id), headers: headers
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["success"]).to be true
      expect(json["data"].length).to eq(1)
      expect(json["data"].first["public_id"]).to eq(batch.public_id)
    end
  end

  describe "GET /api/v1/restaurants/:restaurant_id/vouchers/voucher_batches/:id" do
    it "returns voucher batch details" do
      get api_v1_restaurant_voucher_batch_path(restaurant.public_id, batch.public_id), headers: headers
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["success"]).to be true
      expect(json["data"]["public_id"]).to eq(batch.public_id)
      expect(json["data"]).to have_key("customers")
      expect(json["data"]).to have_key("vouchers")
    end
  end

  describe "POST /api/v1/restaurants/:restaurant_id/vouchers/voucher_batches/:id/resend" do
    it "resends the voucher batch" do
      post resend_api_v1_restaurant_voucher_batch_path(restaurant.public_id, batch.public_id), headers: headers
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["success"]).to be true
    end
  end

  describe "POST /api/v1/restaurants/:restaurant_id/vouchers/voucher_batches/bulk_resend" do
    it "resends multiple voucher batches" do
      post bulk_resend_api_v1_restaurant_voucher_batches_path(restaurant.public_id),
           params: { ids: [ batch.public_id ] }, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["success"]).to be true
    end
  end
end
