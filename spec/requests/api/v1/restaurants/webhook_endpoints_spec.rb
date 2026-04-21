# frozen_string_literal: true

require 'swagger_helper'

RSpec.describe 'Api::V1::Restaurants::WebhookEndpoints', type: :request do
  let(:user) { create(:user, role: :member) }
  let(:restaurant) { create(:restaurant) }
  let!(:restaurant_user) { create(:restaurant_user, user: user, restaurant: restaurant, role: :owner) }
  let(:restaurant_id) { restaurant.public_id }
  let(:Authorization) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    "Bearer #{token}"
  end

  path '/api/v1/restaurants/{restaurant_id}/webhook_endpoints' do
    parameter name: :restaurant_id, in: :path, type: :string

    get 'Lists all webhook endpoints' do
      tags 'Webhook Endpoints'
      produces 'application/json'
      security [ Bearer: [] ]

      response '200', 'endpoints listed' do
        run_test! do |response|
          json = JSON.parse(response.body)
          expect(json["success"]).to be true
          expect(json["data"]).to be_an(Array)
          expect(json["data"].first).to include("slug", "name", "full_url")
        end
      end

      response '401', 'unauthorized' do
        let(:Authorization) { nil }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/webhook_endpoints/{slug}' do
    parameter name: :restaurant_id, in: :path, type: :string
    parameter name: :slug, in: :path, type: :string

    get 'Retrieves a webhook endpoint detail' do
      tags 'Webhook Endpoints'
      produces 'application/json'
      security [ Bearer: [] ]

      response '200', 'endpoint found' do
        let(:slug) { 'onboarding-validate-customer' }
        run_test! do |response|
          json = JSON.parse(response.body)
          expect(json["data"]["slug"]).to eq(slug)
        end
      end

      response '200', 'endpoint found with voucher context' do
        let(:slug) { 'vouchers-auto-distribute' }
        let!(:voucher) { create(:voucher, restaurant: restaurant, active_status: true) }
        run_test! do |response|
          json = JSON.parse(response.body)
          expect(json["data"]["category"]).to eq("vouchers")
          expect(json["data"]["context"]["active_vouchers"]).not_to be_empty
        end
      end

      response '200', 'endpoint found with custom label context' do
        let(:slug) { 'onboarding-register' }
        let!(:custom_label) { create(:custom_label, restaurant: restaurant, label: 'Favorite Dish') }

        run_test! do |response|
          json = JSON.parse(response.body)
          expect(json["data"]["slug"]).to eq(slug)
          expect(json["data"]["selection_mode"]).to eq("multi")
          expect(json["data"]["context"]["custom_labels"]).to include(
            include(
              "public_id" => custom_label.payload,
              "name" => custom_label.label,
              "description" => custom_label.payload
            )
          )
        end
      end

      response '404', 'endpoint not found' do
        let(:slug) { 'non-existent' }
        run_test!
      end
    end
  end
end
