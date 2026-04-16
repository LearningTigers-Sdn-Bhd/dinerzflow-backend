# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Restaurants::RestaurantRecommendations', type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:restaurant) { create(:restaurant) }
  let(:restaurant_id) { restaurant.public_id }
  let(:auth_token) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    "Bearer #{token}"
  end
  let(:headers) { { 'Authorization' => auth_token } }

  describe 'GET /api/v1/restaurants/:restaurant_id/recommendations' do
    let!(:recommendations) { create_list(:restaurant_recommendation, 3, restaurant: restaurant) }

    it 'returns a list of recommendations' do
      get "/api/v1/restaurants/#{restaurant_id}/recommendations", headers: headers
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['success']).to be true
      expect(json['data'].length).to eq(3)
      expect(json['data'].map { |row| row['send_order'] }).to eq([ 1, 2, 3 ])
    end
  end

  describe 'POST /api/v1/restaurants/:restaurant_id/recommendations' do
    let(:valid_params) do
      {
        recommendation: {
          name: 'New Recommendation',
          media_type: 'image',
          message: 'Check this out',
          image_token: SecureRandom.uuid
        }
      }
    end

    it 'creates a recommendation' do
      expect {
        post "/api/v1/restaurants/#{restaurant_id}/recommendations", params: valid_params, headers: headers, as: :json
      }.to change(RestaurantRecommendation, :count).by(1)
      expect(response).to have_http_status(:created)
    end

    context 'with invalid params' do
      it 'returns 422' do
        post "/api/v1/restaurants/#{restaurant_id}/recommendations", params: { recommendation: { name: '' } }, headers: headers, as: :json
        expect(response).to have_http_status(:unprocessable_content)
      end
    end
  end

  describe 'PATCH /api/v1/restaurants/:restaurant_id/recommendations/:id' do
    let(:recommendation) { create(:restaurant_recommendation, restaurant: restaurant) }

    it 'updates the recommendation' do
      patch "/api/v1/restaurants/#{restaurant_id}/recommendations/#{recommendation.public_id}",
            params: { recommendation: { name: 'Updated Name' } }, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      expect(recommendation.reload.name).to eq('Updated Name')
    end
  end

  describe 'PATCH /api/v1/restaurants/:restaurant_id/recommendations/reorder' do
    let!(:first_recommendation) { create(:restaurant_recommendation, restaurant: restaurant) }
    let!(:second_recommendation) { create(:restaurant_recommendation, restaurant: restaurant) }
    let!(:third_recommendation) { create(:restaurant_recommendation, restaurant: restaurant) }

    it 'reorders recommendations when payload contains the full list' do
      patch "/api/v1/restaurants/#{restaurant_id}/recommendations/reorder",
        params: {
          ordered_public_ids: [
            third_recommendation.public_id,
            first_recommendation.public_id,
            second_recommendation.public_id
          ]
        },
        headers: headers,
        as: :json

      expect(response).to have_http_status(:ok)

      json = JSON.parse(response.body)
      expect(json['success']).to be true
      expect(json['data'].map { |row| row['public_id'] }).to eq([
        third_recommendation.public_id,
        first_recommendation.public_id,
        second_recommendation.public_id
      ])
      expect(json['data'].map { |row| row['send_order'] }).to eq([ 1, 2, 3 ])
    end

    it 'returns 422 when payload has duplicated IDs' do
      patch "/api/v1/restaurants/#{restaurant_id}/recommendations/reorder",
        params: {
          ordered_public_ids: [
            first_recommendation.public_id,
            first_recommendation.public_id,
            third_recommendation.public_id
          ]
        },
        headers: headers,
        as: :json

      expect(response).to have_http_status(:unprocessable_content)
    end

    it 'returns 422 when payload does not include the complete list' do
      patch "/api/v1/restaurants/#{restaurant_id}/recommendations/reorder",
        params: {
          ordered_public_ids: [
            first_recommendation.public_id,
            second_recommendation.public_id
          ]
        },
        headers: headers,
        as: :json

      expect(response).to have_http_status(:unprocessable_content)
    end

    context 'when user is a restaurant member without edit permission' do
      let(:user) { create(:user) }

      before do
        create(:restaurant_user, restaurant: restaurant, user: user, role: :member)
      end

      it 'returns forbidden' do
        patch "/api/v1/restaurants/#{restaurant_id}/recommendations/reorder",
          params: {
            ordered_public_ids: [
              third_recommendation.public_id,
              first_recommendation.public_id,
              second_recommendation.public_id
            ]
          },
          headers: headers,
          as: :json

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe 'DELETE /api/v1/restaurants/:restaurant_id/recommendations/:id' do
    let!(:recommendation) { create(:restaurant_recommendation, restaurant: restaurant) }

    it 'deletes the recommendation' do
      expect {
        delete "/api/v1/restaurants/#{restaurant_id}/recommendations/#{recommendation.public_id}", headers: headers
      }.to change(RestaurantRecommendation, :count).by(-1)
      expect(response).to have_http_status(:ok)
    end
  end
end
