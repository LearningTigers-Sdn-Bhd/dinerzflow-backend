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

    get 'Lists all features with enabled state' do
      tags 'Restaurant Features'
      produces 'application/json'
      security [ Bearer: [] ]

      response '200', 'features found' do
        let!(:feature) do
          create(:restaurant_feature, restaurant: restaurant, feature: :surprise_mechanics, is_enabled: false)
        end

        run_test! do |response|
          data = JSON.parse(response.body)['data']

          expect(data).to include(
            include('feature' => 'table_reservation', 'enabled' => false),
            include('feature' => 'surprise_mechanics', 'enabled' => false),
            include('feature' => 'expose_api_docs', 'enabled' => false),
            include('feature' => 'pos_system_integration', 'enabled' => false)
          )
        end
      end
    end

    post 'Creates or re-enables a feature' do
      tags 'Restaurant Features'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :feature_data, in: :body, schema: {
        type: :object,
        properties: {
          feature: {
            type: :object,
            properties: {
              feature: { type: :string },
              config: { type: :object }
            }
          }
        }
      }

      response '201', 'feature created' do
        let(:feature_data) do
          {
            feature: {
              feature: 'pos_system_integration',
              config: { domain_name: 'pos.example.com', brand_name: 'eats365' }
            }
          }
        end

        run_test! do |response|
          data = JSON.parse(response.body)['data']

          expect(data['feature']).to eq('pos_system_integration')
          expect(data['enabled']).to eq(true)
          expect(data.dig('config', 'domain_name')).to eq('pos.example.com')
        end
      end

      response '201', 'feature re-enabled idempotently' do
        let!(:feature) do
          create(
            :restaurant_feature,
            restaurant: restaurant,
            feature: :pos_system_integration,
            is_enabled: false,
            config: { domain_name: 'old.example.com', brand_name: 'xilnex' }
          )
        end
        let(:feature_data) do
          {
            feature: {
              feature: 'pos_system_integration',
              config: { domain_name: 'new.example.com', brand_name: 'ai-order-pos' }
            }
          }
        end

        run_test! do |response|
          data = JSON.parse(response.body)['data']

          expect(data['enabled']).to eq(true)
          expect(data.dig('config', 'domain_name')).to eq('new.example.com')
          expect(feature.reload).to be_enabled
        end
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
        let!(:record) do
          create(
            :restaurant_feature,
            restaurant: restaurant,
            feature: :pos_system_integration,
            is_enabled: false,
            config: { domain_name: 'saved.example.com', brand_name: 'eats365' }
          )
        end
        let(:id) { 'pos_system_integration' }

        run_test! do |response|
          data = JSON.parse(response.body)['data']

          expect(data['feature']).to eq('pos_system_integration')
          expect(data['enabled']).to eq(false)
          expect(data.dig('config', 'domain_name')).to eq('saved.example.com')
        end
      end

      response '200', 'missing feature returns disabled state' do
        let(:id) { 'pos_system_integration' }

        run_test! do |response|
          data = JSON.parse(response.body)['data']

          expect(data).to eq(
            'feature' => 'pos_system_integration',
            'enabled' => false,
            'config' => nil
          )
        end
      end
    end

    patch 'Updates a feature configuration' do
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
        let!(:record) { create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation) }
        let(:id) { 'table_reservation' }
        let(:feature_data) { { feature: { config: { open_hour: '09:00' } } } }

        run_test! do |response|
          data = JSON.parse(response.body)['data']
          expect(data['enabled']).to eq(true)
          expect(data['config']['open_hour']).to eq('09:00')
        end
      end

      response '404', 'feature not found' do
        let(:id) { 'table_reservation' }
        let(:feature_data) { { feature: { config: { open_hour: '09:00' } } } }

        run_test!
      end

      response '422', 'invalid config' do
        let!(:record) { create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation) }
        let(:id) { 'table_reservation' }
        let(:feature_data) { { feature: { config: { open_hour: 'invalid' } } } }
        run_test!
      end
    end

    delete 'Disables a feature' do
      tags 'Restaurant Features'
      security [ Bearer: [] ]
      parameter name: :wipe, in: :query, type: :boolean, required: false

      response '200', 'feature disabled' do
        let!(:record) do
          create(
            :restaurant_feature,
            restaurant: restaurant,
            feature: :pos_system_integration,
            config: { domain_name: 'saved.example.com', brand_name: 'xilnex' }
          )
        end
        let(:id) { 'pos_system_integration' }
        let(:wipe) { false }

        run_test! do |response|
          data = JSON.parse(response.body)['data']

          expect(data['enabled']).to eq(false)
          expect(data.dig('config', 'domain_name')).to eq('saved.example.com')
          expect(record.reload).not_to be_enabled
        end
      end

      response '200', 'feature disabled and wiped' do
        let!(:record) do
          create(
            :restaurant_feature,
            restaurant: restaurant,
            feature: :pos_system_integration,
            config: { domain_name: 'saved.example.com', brand_name: 'xilnex' }
          )
        end
        let(:id) { 'pos_system_integration' }
        let(:wipe) { true }

        run_test! do |response|
          data = JSON.parse(response.body)['data']

          expect(data['enabled']).to eq(false)
          expect(data['config']).to eq({})
          expect(record.reload.config).to eq({})
        end
      end
    end
  end
end
