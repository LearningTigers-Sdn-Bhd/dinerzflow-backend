# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Api::V1::Restaurants::Vouchers::Redeems", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:jwt_token) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    token
  end
  let(:api_key) { create(:api_key, user: user) }
  let(:restaurant) { create(:restaurant) }
  let(:restaurant_id) { restaurant.public_id }
  let(:voucher) { create(:voucher, restaurant: restaurant, max_redemption: 1) }
  let(:customer) { create(:customer, restaurant: restaurant, name: "John Doe") }
  let(:customer_voucher) { create(:customer_voucher, customer: customer, voucher: voucher) }

  describe "POST /vouchers/redeems" do
    let(:path) { "/api/v1/restaurants/#{restaurant_id}/vouchers/redeems" }
    let(:params) do
      {
        public_id: customer_voucher.public_id,
        original_price: 100.0,
        final_price: 90.0,
        discounted_price: 10.0
      }
    end

    it "redeems a voucher and records amounts" do
      post path, params: params, headers: { "Authorization" => "Bearer #{jwt_token}" }

      expect(response).to have_http_status(:ok)
      expect(customer_voucher.redemptions.count).to eq(1)

      redemption = customer_voucher.redemptions.last
      expect(redemption.redeemer_id).to eq(user.id)
      expect(redemption.original_transaction_amount.to_f).to eq(100.0)
      expect(redemption.final_transaction_amount.to_f).to eq(90.0)
      expect(redemption.discounted_transaction_amount.to_f).to eq(10.0)
    end

    it "redeems a voucher with API key auth" do
      post path, params: params, headers: { "Authorization" => "Bearer #{api_key.raw_token}" }

      expect(response).to have_http_status(:ok)
      expect(customer_voucher.redemptions.count).to eq(1)
      expect(customer_voucher.redemptions.last.redeemer_id).to eq(user.id)
    end
  end

  describe "GET /vouchers/redeems/:id/verify" do
    let(:path) { "/api/v1/restaurants/#{restaurant_id}/vouchers/redeems/#{customer_voucher.public_id}/verify" }

    it "verifies a valid voucher" do
      get path, headers: { "Authorization" => "Bearer #{jwt_token}" }

      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)['data']
      expect(data['customer']['name']).to eq("John Doe")
      expect(data['voucher']['name']).to eq(voucher.name)
    end

    it "returns error if voucher already used" do
      create(:customer_voucher_redemption, customer_voucher: customer_voucher)

      get path, headers: { "Authorization" => "Bearer #{jwt_token}" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(JSON.parse(response.body)['message']).to include("Maximum redemptions reached")
    end

    it "returns error if voucher belongs to another restaurant" do
      other_restaurant = create(:restaurant)
      other_cv = create(:customer_voucher, voucher: create(:voucher, restaurant: other_restaurant))

      get "/api/v1/restaurants/#{restaurant_id}/vouchers/redeems/#{other_cv.public_id}/verify",
          headers: { "Authorization" => "Bearer #{jwt_token}" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(JSON.parse(response.body)['message']).to eq("Voucher not found.")
    end

    it "verifies a valid voucher with API key auth" do
      get path, headers: { "Authorization" => "Bearer #{api_key.raw_token}" }

      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)['data']
      expect(data['customer']['name']).to eq("John Doe")
      expect(data['voucher']['name']).to eq(voucher.name)
    end
  end
end
