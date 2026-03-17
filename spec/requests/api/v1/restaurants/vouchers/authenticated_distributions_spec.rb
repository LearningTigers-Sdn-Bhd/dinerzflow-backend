# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Api::V1::Restaurants::Vouchers::AuthenticatedDistributions", type: :request do
  include Devise::Test::IntegrationHelpers
  let(:user) { create(:user) }
  let(:restaurant) { create(:restaurant) }
  let!(:voucher) { create(:voucher, restaurant: restaurant, code: 'V1') }
  let!(:customer) { create(:customer, restaurant: restaurant) }

  before do
    create(:restaurant_user, user: user, restaurant: restaurant, role: 'admin')
    sign_in user
  end

  describe "POST /vouchers/:id/distribute_to_all" do
    it "distributes a specific voucher to all customers" do
      expect {
        post "/api/v1/restaurants/#{restaurant.public_id}/vouchers/#{voucher.public_id}/distribute_to_all"
      }.to change(CustomerVoucher, :count).by(1)
      
      expect(response).to have_http_status(:ok)
    end
  end

  describe "POST /distribute_all_to_all" do
    it "distributes all vouchers to all customers" do
      create(:voucher, restaurant: restaurant, code: 'V2')
      
      expect {
        post "/api/v1/restaurants/#{restaurant.public_id}/vouchers/distribute_all_to_all"
      }.to change(CustomerVoucher, :count).by(2)
      
      expect(response).to have_http_status(:ok)
    end
  end

  describe "GET /customer_vouchers" do
    it "returns a specific customer's vouchers" do
      create(:customer_voucher, customer: customer, voucher: voucher)
      
      get "/api/v1/restaurants/#{restaurant.public_id}/vouchers/customer_vouchers", 
          params: { public_id: customer.public_id }
      
      expect(response).to have_http_status(:ok)
      expect(json_response['vouchers'].length).to eq(1)
    end
  end

  def json_response
    JSON.parse(response.body)
  end
end
