# frozen_string_literal: true

require 'swagger_helper'

RSpec.describe 'Api::V1::Restaurants::Reservations::TableReservationConfigs', type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:Authorization) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    "Bearer #{token}"
  end
  let(:restaurant) { create(:restaurant) }
  let(:restaurant_id) { restaurant.public_id }

  path '/api/v1/restaurants/{restaurant_id}/reservations/config' do
    parameter name: :restaurant_id, in: :path, type: :string

    get 'Retrieves table reservation config' do
      tags 'Reservation Configuration'
      produces 'application/json'
      security [ Bearer: [] ]

      response '200', 'config found' do
        let!(:feature) { create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation, config: { "open_hour" => "10:00" }) }
        run_test! do |response|
          data = JSON.parse(response.body)['data']
          expect(data['open_hour']).to eq('10:00')
        end
      end
    end

    patch 'Updates table reservation config' do
      tags 'Reservation Configuration'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :config_data, in: :body, schema: {
        type: :object,
        properties: {
          table_reservation_config: {
            type: :object,
            properties: {
              config: { type: :object }
            }
          }
        }
      }

      response '200', 'config updated' do
        let(:config_data) { { table_reservation_config: { config: { open_hour: '11:00' } } } }
        run_test! do |response|
          data = JSON.parse(response.body)['data']
          expect(data['open_hour']).to eq('11:00')
        end
      end

      response '422', 'invalid config' do
        let(:config_data) { { table_reservation_config: { config: { open_hour: 'invalid' } } } }
        run_test!
      end
    end
  end
end
