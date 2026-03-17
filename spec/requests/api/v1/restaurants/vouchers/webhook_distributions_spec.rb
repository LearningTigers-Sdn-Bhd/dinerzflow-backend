# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Api::V1::Restaurants::Vouchers::WebhookDistributions", type: :request do
  let(:restaurant) { create(:restaurant) }
  let!(:voucher) { create(:voucher, restaurant: restaurant, code: 'TESTVOUCHER') }
  let(:phone) { '0123456789' }

  describe "POST /auto_distribute" do
    it "distributes a voucher to a new customer with name and email" do
      name = 'John Doe'
      email = 'john@example.com'
      expect {
        post "/api/v1/restaurants/#{restaurant.public_id}/vouchers/webhooks/auto_distribute", 
             params: { phone: phone, voucher_code: voucher.code, name: name, email: email }
      }.to change(Customer, :count).by(1)
      
      customer = Customer.find_by(phone: phone)
      expect(customer.name).to eq(name)
      expect(customer.email).to eq(email)
    end
  end

  describe "POST /auto_distribute_all" do
    it "distributes all vouchers to a customer" do
      post "/api/v1/restaurants/#{restaurant.public_id}/vouchers/webhooks/auto_distribute_all", 
           params: { phone: phone }
      
      expect(response).to have_http_status(:ok)
      expect(json_response['public_ids']).to be_an(Array)
    end

    it "creates a new customer with name and email when distributing all" do
      name = 'Jane Doe'
      email = 'jane@example.com'
      expect {
        post "/api/v1/restaurants/#{restaurant.public_id}/vouchers/webhooks/auto_distribute_all", 
             params: { phone: '9876543210', name: name, email: email }
      }.to change(Customer, :count).by(1)
      
      customer = Customer.find_by(phone: '9876543210')
      expect(customer.name).to eq(name)
      expect(customer.email).to eq(email)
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
