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

  let(:headers) { { "Authorization" => "Bearer #{api_key.raw_token}" } }

  before do
    customer_voucher # ensure assignment exists
  end

  describe "POST /api/v1/webhooks/vouchers/claim_batch" do
    context "with selective scope" do
      let(:batch) do
        b = VoucherBatch.create!(
          restaurant: restaurant,
          scope: "selective",
          event_message: "festives"
        )
        b.vouchers << voucher
        b.customers << customer
        b
      end

      it "returns success for authorized customer" do
        post "/api/v1/webhooks/vouchers/claim_batch",
             params: { batch_id: batch.public_id, phone: customer.phone },
             headers: headers

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json["success"]).to be true
        expect(json["customer_vouchers"]).to include(
          { "public_id" => customer_voucher.public_id, "code" => customer_voucher.code }
        )
      end

      it "returns 403 for unauthorized customer" do
        other_customer = create(:customer, restaurant: restaurant)
        post "/api/v1/webhooks/vouchers/claim_batch",
             params: { batch_id: batch.public_id, phone: other_customer.phone },
             headers: headers

        expect(response).to have_http_status(:forbidden)
      end
    end

    context "with all scope" do
      let(:batch) do
        b = VoucherBatch.create!(
          restaurant: restaurant,
          scope: "all",
          event_message: "festives"
        )
        b.vouchers << voucher
        b
      end

      it "returns success for any customer in the restaurant" do
        # Create a customer who was NOT explicitly added to the batch
        any_customer = create(:customer, restaurant: restaurant)
        create(:customer_voucher, customer: any_customer, voucher: voucher)

        post "/api/v1/webhooks/vouchers/claim_batch",
             params: { batch_id: batch.public_id, phone: any_customer.phone },
             headers: headers

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json["success"]).to be true
      end
    end

    it "returns 404 for non-existent batch" do
      post "/api/v1/webhooks/vouchers/claim_batch",
           params: { batch_id: "NON_EXISTENT", phone: customer.phone },
           headers: headers
      expect(response).to have_http_status(:not_found)
    end
  end
end
