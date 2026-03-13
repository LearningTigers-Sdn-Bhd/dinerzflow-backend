# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Api::V1::Restaurants::Vouchers::WebhookDistributions", type: :request do
  let(:restaurant) { create(:restaurant) }
  let!(:voucher) { create(:voucher, restaurant: restaurant, code: 'WELCOME10', active_status: true) }
  let(:phone) { '1234567890' }

  describe "POST /auto_distribute" do
    let(:path) { "/api/v1/restaurants/#{restaurant.public_id}/vouchers/auto_distribute" }

    it "distributes a single voucher" do
      post path, params: { phone: phone, voucher_code: voucher.code }
      
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['success']).to be true
      expect(Customer.find_by(phone: phone).vouchers).to include(voucher)
    end

    it "returns error if voucher not found" do
      post path, params: { phone: phone, voucher_code: 'NONEXISTENT' }
      
      expect(response).to have_http_status(:unprocessable_content)
      expect(JSON.parse(response.body)['success']).to be false
    end
  end

  describe "POST /auto_distribute_all" do
    let(:path) { "/api/v1/restaurants/#{restaurant.public_id}/vouchers/auto_distribute_all" }
    let!(:voucher2) { create(:voucher, restaurant: restaurant, active_status: true) }

    it "distributes all active vouchers" do
      post path, params: { phone: phone }
      
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['success']).to be true
      expect(Customer.find_by(phone: phone).vouchers.count).to eq(2)
    end
  end

  describe "POST /redeem" do
    let(:path) { "/api/v1/restaurants/#{restaurant.public_id}/vouchers/redeem" }
    let(:customer) { create(:customer, restaurant: restaurant, phone: phone) }
    let(:cv) { create(:customer_voucher, customer: customer, voucher: voucher) }

    it "redeems the voucher" do
      post path, params: { public_id: cv.public_id }
      
      expect(response).to have_http_status(:ok)
      expect(cv.reload.redeem_count).to eq(1)
    end

    it "fails if public_id is invalid" do
      post path, params: { public_id: '00000000-0000-0000-0000-000000000000' }
      
      expect(response).to have_http_status(:unprocessable_content)
      expect(JSON.parse(response.body)['success']).to be false
    end
  end
end
