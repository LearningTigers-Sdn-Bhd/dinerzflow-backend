# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Api::V1::Restaurants::Vouchers::WebhookDistributions", type: :request do
  let(:restaurant) { create(:restaurant) }
  let!(:voucher) { create(:voucher, restaurant: restaurant, code: 'TESTVOUCHER') }
  let(:phone) { '0123456789' }

  describe "POST /auto_distribute" do
    it "distributes a voucher to a customer" do
      post "/api/v1/restaurants/#{restaurant.public_id}/vouchers/webhooks/auto_distribute", 
           params: { phone: phone, voucher_code: voucher.code }
      
      expect(response).to have_http_status(:ok)
      expect(json_response['success']).to be true
      expect(json_response['public_id']).to be_present
    end
  end

  describe "POST /auto_distribute_all" do
    it "distributes all vouchers to a customer" do
      post "/api/v1/restaurants/#{restaurant.public_id}/vouchers/webhooks/auto_distribute_all", 
           params: { phone: phone }
      
      expect(response).to have_http_status(:ok)
      expect(json_response['public_ids']).to be_an(Array)
    end
  end

  describe "GET /fetch_customer_vouchers" do
    it "returns customer vouchers" do
      customer = create(:customer, restaurant: restaurant, phone: phone)
      create(:customer_voucher, customer: customer, voucher: voucher)

      get "/api/v1/restaurants/#{restaurant.public_id}/vouchers/webhooks/fetch_customer_vouchers", 
          params: { phone: phone }
      
      expect(response).to have_http_status(:ok)
      expect(json_response['vouchers']).not_to be_empty
    end
  end

  def json_response
    JSON.parse(response.body)
  end
end
