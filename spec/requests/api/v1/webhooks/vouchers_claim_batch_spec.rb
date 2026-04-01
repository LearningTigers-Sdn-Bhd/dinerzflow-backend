# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V1::Webhooks::Vouchers", type: :request do
  let(:user) { create(:user) }
  let(:api_key) { create(:api_key, user: user) }
  let(:restaurant) { create(:restaurant) }
  let!(:restaurant_user) { create(:restaurant_user, restaurant: restaurant, user: user, role: :owner) }
  
  let(:customer) { create(:customer, restaurant: restaurant) }
  let(:voucher) { create(:voucher, restaurant: restaurant) }
  let(:customer_voucher) { create(:customer_voucher, customer: customer, voucher: voucher) }
  let(:batch) do
    VoucherBatch.create!(
      restaurant: restaurant,
      voucher_ids: [voucher.id],
      customer_ids: [customer.id],
      scope: "selective",
      event_message: "festives"
    )
  end

  describe "POST /api/v1/webhooks/vouchers/claim_batch" do
    let(:headers) { { "Authorization" => "Bearer #{api_key.raw_token}" } }
    let(:params) { { batch_id: batch.public_id, phone: customer.phone } }

    before do
      customer_voucher # ensure assignment exists
    end

    it "returns the specific customer voucher public IDs" do
      post "/api/v1/webhooks/vouchers/claim_batch", params: params, headers: headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["success"]).to be true
      expect(json["voucher_public_ids"]).to include(customer_voucher.public_id)
      expect(json["voucher_public_ids"]).not_to include(voucher.public_id)
    end

    it "returns 404 for invalid batch ID" do
      post "/api/v1/webhooks/vouchers/claim_batch", params: { batch_id: "wrong", phone: customer.phone }, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it "returns 403 if customer is not in the selective batch" do
      other_customer = create(:customer, restaurant: restaurant)
      post "/api/v1/webhooks/vouchers/claim_batch", params: { batch_id: batch.public_id, phone: other_customer.phone }, headers: headers
      expect(response).to have_http_status(:forbidden)
    end
  end
end
