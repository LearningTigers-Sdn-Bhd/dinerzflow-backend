# frozen_string_literal: true

require 'swagger_helper'

RSpec.describe 'Api::V1::Restaurants::RestaurantFeatures', type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:Authorization) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    "Bearer #{token}"
  end
  let(:restaurant) { create(:restaurant) }
  let(:restaurant_id) { restaurant.public_id }

  path '/api/v1/restaurants/{restaurant_id}/features' do
    parameter name: :restaurant_id, in: :path, type: :string

    get 'Lists all features' do
      tags 'Restaurant Features'
      produces 'application/json'
      security [ Bearer: [] ]

      response '200', 'features found' do
        let!(:feature) { create(:restaurant_feature, restaurant: restaurant) }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/features/{id}' do
    parameter name: :restaurant_id, in: :path, type: :string
    parameter name: :id, in: :path, type: :string, description: 'Feature name (e.g. table_reservation)'

    get 'Retrieves a feature' do
      tags 'Restaurant Features'
      produces 'application/json'
      security [ Bearer: [] ]

      response '200', 'feature found' do
        let!(:record) { create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation) }
        let(:id) { 'table_reservation' }
        run_test!
      end

      response '404', 'feature not found' do
        let(:id) { 'non_existent' }
        run_test!
      end
    end

    patch 'Updates/Enables a feature' do
      tags 'Restaurant Features'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :feature_data, in: :body, schema: {
        type: :object,
        properties: {
          feature: {
            type: :object,
            properties: {
              config: { type: :object }
            }
          }
        }
      }

      response '200', 'feature updated' do
        let(:id) { 'table_reservation' }
        let(:feature_data) { { feature: { config: { open_hour: '09:00' } } } }
        run_test! do |response|
          data = JSON.parse(response.body)['data']
          expect(data['config']['open_hour']).to eq('09:00')
        end
      end

      response '422', 'invalid config' do
        let(:id) { 'table_reservation' }
        let(:feature_data) { { feature: { config: { open_hour: 'invalid' } } } }
        run_test!
      end
    end

    delete 'Disables a feature' do
      tags 'Restaurant Features'
      security [ Bearer: [] ]

      response '200', 'feature disabled' do
        let!(:record) { create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation) }
        let(:id) { 'table_reservation' }
        run_test!
      end
    end
  end
end
