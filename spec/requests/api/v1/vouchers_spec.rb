# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Vouchers', type: :request do
  let(:user) { create(:user, role: :member) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({}, user) }

  let(:restaurant) { create(:restaurant) }
  let(:other_restaurant) { create(:restaurant) }

  let!(:membership) { create(:restaurant_user, user: user, restaurant: restaurant, role: :admin) }

  let!(:voucher) { create(:voucher, restaurant: restaurant, max_redemption: 2, active_status: true) }
  let!(:other_voucher) { create(:voucher, restaurant: other_restaurant, max_redemption: 2, active_status: true) }

  let!(:customer) { create(:customer, restaurant: restaurant, name: 'John Doe') }
  let!(:other_customer) { create(:customer, restaurant: other_restaurant, name: 'Jane Roe') }

  let!(:customer_voucher) { create(:customer_voucher, customer: customer, voucher: voucher, code: 'TEST1234') }
  let!(:other_customer_voucher) { create(:customer_voucher, customer: other_customer, voucher: other_voucher, code: 'OTHR1234') }

  describe 'GET /api/v1/vouchers/verify' do
    it 'verifies an accessible voucher by query' do
      get '/api/v1/vouchers/verify', params: { query: customer_voucher.public_id }, headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['success']).to be true
      expect(json['data']['customer']['name']).to eq('John Doe')
      expect(json['data']['restaurant']['public_id']).to eq(restaurant.public_id)
    end

    it 'masks inaccessible voucher as not found' do
      get '/api/v1/vouchers/verify', params: { query: other_customer_voucher.public_id }, headers: auth_headers

      expect(response).to have_http_status(:not_found)
      json = JSON.parse(response.body)
      expect(json['success']).to be false
      expect(json['message']).to eq('Voucher not found.')
    end
  end

  describe 'POST /api/v1/vouchers/redeem' do
    let(:payload) do
      {
        public_id: customer_voucher.public_id,
        original_price: 100.0,
        final_price: 90.0,
        discounted_price: 10.0
      }
    end

    it 'redeems an accessible voucher' do
      expect do
        post '/api/v1/vouchers/redeem', params: payload, headers: auth_headers
      end.to change(CustomerVoucherRedemption, :count).by(1)

      expect(response).to have_http_status(:ok)
      redemption = customer_voucher.redemptions.order(created_at: :desc).first
      expect(redemption.redeemer_id).to eq(user.id)
    end

    it 'masks inaccessible voucher as not found' do
      post '/api/v1/vouchers/redeem',
           params: payload.merge(public_id: other_customer_voucher.public_id),
           headers: auth_headers

      expect(response).to have_http_status(:not_found)
      json = JSON.parse(response.body)
      expect(json['success']).to be false
      expect(json['message']).to eq('Voucher not found.')
    end
  end

  describe 'GET /api/v1/vouchers/analytics' do
    before do
      create(:customer_voucher_redemption, customer_voucher: customer_voucher, redeemed_at: Time.current)
      create(:customer_voucher_redemption, customer_voucher: customer_voucher, redeemed_at: 1.day.ago)
    end

    it 'returns combined analytics for authorized scope' do
      get '/api/v1/vouchers/analytics', params: { period: 14 }, headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['success']).to be true
      expect(json['data']).to include('summary', 'top_vouchers', 'recent_activity', 'redemption_trends')
    end

    it 'returns analytics for a filtered authorized restaurant' do
      get '/api/v1/vouchers/analytics',
          params: { restaurant_id: restaurant.public_id, period: 7, start_date: Date.current.to_s },
          headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['success']).to be true
    end

    it 'returns not found for unauthorized restaurant filter' do
      get '/api/v1/vouchers/analytics', params: { restaurant_id: other_restaurant.public_id }, headers: auth_headers

      expect(response).to have_http_status(:not_found)
      json = JSON.parse(response.body)
      expect(json['success']).to be false
      expect(json['message']).to eq('Restaurant not found.')
    end
  end
end
