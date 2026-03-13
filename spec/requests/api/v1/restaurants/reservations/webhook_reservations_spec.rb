# frozen_string_literal: true

require 'swagger_helper'

RSpec.describe 'Api::V1::Restaurants::Reservations::WebhookReservations', type: :request do
  let(:restaurant) { create(:restaurant) }
  let!(:feature) { create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation) }
  let(:restaurant_id) { restaurant.public_id }
  let(:customer) { create(:customer, restaurant: restaurant, phone: '+1234567890') }

  path '/api/v1/restaurants/{restaurant_id}/reservations/book_init' do
    post 'Initialize a booking by checking if customer exists' do
      tags 'Webhooks'
      consumes 'application/json'
      produces 'application/json'
      parameter name: :restaurant_id, in: :path, type: :string
      parameter name: :params, in: :body, schema: {
        type: :object,
        properties: {
          phone: { type: :string, example: '+1234567890' }
        },
        required: %w[phone]
      }

      response '200', 'Customer check completed' do
        let(:params) { { phone: '+1234567890' } }
        run_test! do |response|
          data = JSON.parse(response.body)
          expect(data).to have_key('exists')
        end
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/reservations/auto_book' do
    post 'Auto-book a reservation' do
      tags 'Webhooks'
      consumes 'application/json'
      produces 'application/json'
      parameter name: :restaurant_id, in: :path, type: :string
      parameter name: :params, in: :body, schema: {
        type: :object,
        properties: {
          customer: {
            type: :object,
            properties: {
              name: { type: :string },
              email: { type: :string },
              phone: { type: :string }
            },
            required: %w[name phone]
          },
          reservation: {
            type: :object,
            properties: {
              party_size: { type: :integer },
              date: { type: :string, example: '2026-03-10' },
              shift: { type: :string, enum: %w[lunch dinner], example: 'lunch' },
              notes: { type: :string }
            },
            required: %w[party_size date shift]
          }
        }
      }

      response '201', 'Reservation created' do
        let(:section) { create(:section, restaurant: restaurant) }
        let!(:table) { create(:table, section: section, capacity: 4) }
        let(:params) do
          {
            customer: { name: 'John Doe', phone: '+1234567890' },
            reservation: {
              party_size: 4,
              date: '2026-03-10',
              shift: 'lunch'
            }
          }
        end
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/reservations/fetch' do
    get 'Fetch active reservations by phone' do
      tags 'Webhooks'
      produces 'application/json'
      parameter name: :restaurant_id, in: :path, type: :string
      parameter name: :phone, in: :query, type: :string

      response '200', 'Reservations found' do
        let!(:reservation) { create(:reservation, customer: customer, status: :confirmed, start_time: Time.current + 1.day) }
        let(:phone) { '+1234567890' }
        run_test! do |response|
          data = JSON.parse(response.body)
          expect(data['data']).to be_present
        end
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/reservations/cancel' do
    patch 'Cancel a reservation' do
      tags 'Webhooks'
      produces 'application/json'
      parameter name: :restaurant_id, in: :path, type: :string
      parameter name: :id, in: :query, type: :integer

      response '200', 'Reservation cancelled' do
        let(:reservation) { create(:reservation, customer: customer, status: :confirmed) }
        let(:id) { reservation.id }
        run_test! do |response|
          data = JSON.parse(response.body)
          expect(data['message']).to match(/successfully cancelled/)
        end
      end
    end
  end
end
