# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Apidocs::Restaurants', type: :request do
  let(:restaurant) { create(:restaurant) }
  
  describe 'GET /api/v1/apidocs/restaurants/:id' do
    context 'when api docs are exposed' do
      before do
        create(:restaurant_feature, restaurant: restaurant, feature: 'expose_api_docs')
      end

      it 'returns restaurant details without authentication' do
        get "/api/v1/apidocs/restaurants/#{restaurant.public_id}"
        
        expect(response).to have_http_status(:success)
        json = JSON.parse(response.body)
        expect(json['data']['public_id']).to eq(restaurant.public_id)
        expect(json['data']['name']).to eq(restaurant.name)
      end
    end

    context 'when api docs are NOT exposed' do
      it 'returns forbidden' do
        get "/api/v1/apidocs/restaurants/#{restaurant.public_id}"
        
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when restaurant does not exist' do
      it 'returns not found' do
        get "/api/v1/apidocs/restaurants/non-existent"
        
        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
