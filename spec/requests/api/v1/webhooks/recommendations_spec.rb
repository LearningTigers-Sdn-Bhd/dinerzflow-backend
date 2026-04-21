# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Webhooks::Recommendations', type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:restaurant) { create(:restaurant) }
  let(:api_key) { create(:api_key) } # Ensure an api_key exists for auth
  let(:headers) { { 'Authorization' => "Bearer #{api_key.raw_token}" } }

  describe 'GET /api/v1/webhooks/recommendations' do
    let!(:first_recommendation) { create(:restaurant_recommendation, restaurant: restaurant) }
    let!(:second_recommendation) { create(:restaurant_recommendation, restaurant: restaurant) }
    let!(:customer) { create(:customer, restaurant: restaurant, phone: '+60123456789') }

    before do
      customer.customer_loyalty_point.update!(
        current_points: 80,
        lifetime_earned_points: 80,
        lifetime_redeemed_points: 0,
        lifetime_expired_points: 0
      )
    end

    it 'returns recommendations for a restaurant by public_id in restaurant_id param' do
      get '/api/v1/webhooks/recommendations', params: { restaurant_id: restaurant.public_id }, headers: headers
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['success']).to be true
      expect(json['data'].length).to eq(2)
      expect(json['data'].map { |row| row['send_order'] }).to eq([ 1, 2 ])
      expect(json['data'].map { |row| row['public_id'] }).to eq([
        first_recommendation.public_id,
        second_recommendation.public_id
      ])
    end

    it 'returns recommendations for a restaurant by numeric id in restaurant_id param' do
      get '/api/v1/webhooks/recommendations', params: { restaurant_id: restaurant.id }, headers: headers
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['success']).to be true
      expect(json['data'].length).to eq(2)
    end

    it 'accepts phone for internal customer lookup without exposing customer data' do
      points = Customers::LoyaltyPointsService::RECOMMENDATIONS_VIEWED_POINTS
      expect {
        get '/api/v1/webhooks/recommendations', params: { restaurant_id: restaurant.public_id, phone: customer.phone }, headers: headers
      }.to change(CustomerLoyaltyPointTransaction, :count).by(points.positive? ? 1 : 0)

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['success']).to be true
      expect(json['data'].length).to eq(2)
      expect(json).not_to have_key('customer')
      expect(json.to_s).not_to include(customer.phone)
      expect(json.to_s).not_to include(customer.public_id)
      expect(customer.reload.customer_loyalty_point.current_points).to eq(80 + points)

      if points.positive?
        expect(customer.customer_loyalty_point_transactions.order(created_at: :desc).first.metadata).to include('event' => 'recommendations_viewed')
      end
    end

    it 'awards recommendations_viewed only once per day' do
      points = Customers::LoyaltyPointsService::RECOMMENDATIONS_VIEWED_POINTS
      travel_to Time.utc(2026, 4, 20, 2, 0, 0) do
        expect {
          get '/api/v1/webhooks/recommendations', params: { restaurant_id: restaurant.public_id, phone: customer.phone }, headers: headers
        }.to change(CustomerLoyaltyPointTransaction, :count).by(points.positive? ? 1 : 0)

        expect {
          get '/api/v1/webhooks/recommendations', params: { restaurant_id: restaurant.public_id, phone: customer.phone }, headers: headers
        }.not_to change(CustomerLoyaltyPointTransaction, :count)
      end

      travel_to Time.utc(2026, 4, 21, 2, 0, 0) do
        expect {
          get '/api/v1/webhooks/recommendations', params: { restaurant_id: restaurant.public_id, phone: customer.phone }, headers: headers
        }.to change(CustomerLoyaltyPointTransaction, :count).by(points.positive? ? 1 : 0)
      end

      expect(customer.reload.customer_loyalty_point.current_points).to eq(80 + (points * 2))
    end

    it 'ignores unknown phone values and still returns recommendations' do
      get '/api/v1/webhooks/recommendations', params: { restaurant_id: restaurant.public_id, phone: '+60999999999' }, headers: headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['success']).to be true
      expect(json['data'].length).to eq(2)
      expect(json).not_to have_key('customer')
    end

    it 'returns 404 when restaurant is not found' do
      get '/api/v1/webhooks/recommendations', params: { restaurant_id: 'invalid' }, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'returns 422 when restaurant_id is missing' do
      get '/api/v1/webhooks/recommendations', params: {}, headers: headers
      expect(response).to have_http_status(:unprocessable_content)
    end
  end
end
