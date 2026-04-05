# frozen_string_literal: true

require 'swagger_helper'

RSpec.describe 'Api::V1::Restaurants::CustomerLogs', type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:Authorization) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    "Bearer #{token}"
  end
  let(:restaurant) { create(:restaurant) }
  let(:restaurant_id) { restaurant.public_id }
  let!(:customer) { create(:customer, restaurant: restaurant) }
  let(:customer_id) { customer.public_id }

  path '/api/v1/restaurants/{restaurant_id}/customers/{customer_id}/customer_logs' do
    parameter name: :restaurant_id, in: :path, type: :string, description: 'Restaurant public_id'
    parameter name: :customer_id, in: :path, type: :string, description: 'Customer public_id'

    get 'Retrieves all logs for a customer' do
      tags 'Customer Logs'
      produces 'application/json'
      security [ Bearer: [] ]
      parameter name: :page, in: :query, type: :integer, description: 'Page number', required: false
      parameter name: :per_page, in: :query, type: :integer, description: 'Items per page', required: false

      response '200', 'customer logs found' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 data: { type: :array, items: { '$ref' => '#/components/schemas/customer_log' } },
                 meta: { type: :object }
               }

        let!(:logs) { create_list(:customer_log, 3, customer: customer) }
        run_test!
      end
    end

    post 'Creates a customer log entry' do
      tags 'Customer Logs'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :customer_log, in: :body, schema: { '$ref' => '#/components/schemas/customer_log_input' }

      response '201', 'log created' do
        let(:customer_log) { { customer_log: { action_name: 'visited', action_description: 'Walked in for dinner' } } }
        run_test!
      end

      response '422', 'invalid request' do
        schema '$ref' => '#/components/schemas/error_response'
        let(:customer_log) { { customer_log: { action_name: '' } } }
        run_test!
      end
    end
  end
end
