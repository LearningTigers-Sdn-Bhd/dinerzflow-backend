# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Webhooks::Recommendations', type: :request do
  let(:restaurant) { create(:restaurant) }
  let(:api_key) { create(:api_key) } # Ensure an api_key exists for auth
  let(:headers) { { 'Authorization' => "Bearer #{api_key.raw_token}" } }

  describe 'GET /api/v1/webhooks/recommendations' do
    let!(:first_recommendation) { create(:restaurant_recommendation, restaurant: restaurant) }
    let!(:second_recommendation) { create(:restaurant_recommendation, restaurant: restaurant) }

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
