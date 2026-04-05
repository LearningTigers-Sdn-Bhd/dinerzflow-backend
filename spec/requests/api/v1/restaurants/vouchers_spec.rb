# frozen_string_literal: true

require 'swagger_helper'

RSpec.describe 'Api::V1::Restaurants::Vouchers', type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:Authorization) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    "Bearer #{token}"
  end
  let(:restaurant) { create(:restaurant) }
  let(:restaurant_id) { restaurant.public_id }

  path '/api/v1/restaurants/{restaurant_id}/vouchers' do
    parameter name: :restaurant_id, in: :path, type: :string, description: 'Restaurant public_id'

    get 'Retrieves all vouchers for a restaurant' do
      tags 'Vouchers'
      produces 'application/json'
      security [ Bearer: [] ]
      parameter name: :q, in: :query, type: :string, description: 'Search by name', required: false
      parameter name: :status, in: :query, type: :string, enum: [ 'active', 'archived', 'all' ], description: 'Filter by status', required: false
      parameter name: :active_status, in: :query, type: :string, enum: [ 'active', 'inactive' ], description: 'Filter by active status', required: false
      parameter name: :page, in: :query, type: :integer, description: 'Page number', required: false
      parameter name: :per_page, in: :query, type: :integer, description: 'Items per page', required: false

      response '200', 'vouchers found' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 data: { type: :array, items: { '$ref' => '#/components/schemas/voucher' } },
                 meta: { type: :object }
               }

        let!(:vouchers) { create_list(:voucher, 3, restaurant: restaurant) }
        run_test!
      end
    end

    post 'Creates a voucher' do
      tags 'Vouchers'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :voucher, in: :body, schema: { '$ref' => '#/components/schemas/voucher_input' }

      response '201', 'voucher created' do
        let(:voucher) { { voucher: { name: 'New Voucher', code: 'NEW10', voucher_type: 'percentage', value: 10 } } }
        run_test!
      end

      response '422', 'invalid request' do
        let(:voucher) { { voucher: { name: '' } } }
        run_test!
      end

      response '422', 'invalid datetime timezone format' do
        let(:voucher) do
          {
            voucher: {
              name: 'TZ Voucher',
              code: 'TZ10',
              voucher_type: 'percentage',
              value: 10,
              valid_from: '2026-04-03T12:30:00'
            }
          }
        end

        run_test! do |response|
          body = JSON.parse(response.body)
          expect(body['message']).to include('voucher[valid_from] must be ISO8601 with timezone offset')
        end
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/vouchers/{id}' do
    parameter name: :restaurant_id, in: :path, type: :string
    parameter name: :id, in: :path, type: :string, description: 'Voucher public_id'

    get 'Retrieves a voucher' do
      tags 'Vouchers'
      produces 'application/json'
      security [ Bearer: [] ]

      response '200', 'voucher found' do
        let(:record) { create(:voucher, restaurant: restaurant) }
        let(:id) { record.public_id }
        run_test!
      end

      response '404', 'voucher not found' do
        let(:id) { 'invalid' }
        run_test!
      end
    end

    patch 'Updates a voucher' do
      tags 'Vouchers'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :voucher_data, in: :body, schema: { '$ref' => '#/components/schemas/voucher_input' }

      response '200', 'voucher updated' do
        let(:record) { create(:voucher, restaurant: restaurant, is_public: false) }
        let(:id) { record.public_id }
        let(:voucher_data) { { voucher: { is_public: true } } }
        run_test! do |response|
          expect(record.reload.is_public).to be true
        end
      end
    end

    delete 'Archives a voucher (soft delete)' do
      tags 'Vouchers'
      security [ Bearer: [] ]

      response '200', 'voucher archived' do
        let(:record) { create(:voucher, restaurant: restaurant) }
        let(:id) { record.public_id }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/vouchers/{id}/restore' do
    parameter name: :restaurant_id, in: :path, type: :string
    parameter name: :id, in: :path, type: :string

    patch 'Restores an archived voucher' do
      tags 'Vouchers'
      security [ Bearer: [] ]

      response '200', 'voucher restored' do
        let(:record) { create(:voucher, :archived, restaurant: restaurant) }
        let(:id) { record.public_id }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/vouchers/{id}/force_delete' do
    parameter name: :restaurant_id, in: :path, type: :string
    parameter name: :id, in: :path, type: :string

    delete 'Permanently deletes a voucher' do
      tags 'Vouchers'
      security [ Bearer: [] ]

      response '200', 'voucher deleted' do
        let(:record) { create(:voucher, restaurant: restaurant) }
        let(:id) { record.public_id }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/vouchers/bulk_archive' do
    parameter name: :restaurant_id, in: :path, type: :string

    post 'Bulk archives vouchers' do
      tags 'Vouchers'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :body, in: :body, schema: { '$ref' => '#/components/schemas/bulk_ids_input' }

      response '200', 'vouchers archived' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 message: { type: :string }
               }

        let!(:records) { create_list(:voucher, 2, restaurant: restaurant) }
        let(:body) { { ids: records.map(&:public_id) } }
        run_test!
      end

      response '422', 'ids param missing' do
        let(:body) { { ids: [] } }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/vouchers/bulk_restore' do
    parameter name: :restaurant_id, in: :path, type: :string

    post 'Bulk restores archived vouchers' do
      tags 'Vouchers'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :body, in: :body, schema: { '$ref' => '#/components/schemas/bulk_ids_input' }

      response '200', 'vouchers restored' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 message: { type: :string }
               }

        let!(:records) { create_list(:voucher, 2, :archived, restaurant: restaurant) }
        let(:body) { { ids: records.map(&:public_id) } }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/vouchers/bulk_toggle_public' do
    parameter name: :restaurant_id, in: :path, type: :string

    post 'Bulk toggles public status of vouchers' do
      tags 'Vouchers'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :body, in: :body, schema: {
        type: :object,
        properties: {
          ids: { type: :array, items: { type: :string, format: :uuid } },
          is_public: { type: :boolean }
        },
        required: [ 'ids', 'is_public' ]
      }

      response '200', 'vouchers updated' do
        let!(:records) { create_list(:voucher, 2, restaurant: restaurant, is_public: false) }
        let(:body) { { ids: records.map(&:public_id), is_public: true } }
        run_test! do |response|
          expect(records.first.reload.is_public).to be true
        end
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/vouchers/bulk_force_delete' do
    parameter name: :restaurant_id, in: :path, type: :string

    delete 'Permanently deletes multiple vouchers' do
      tags 'Vouchers'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :body, in: :body, schema: { '$ref' => '#/components/schemas/bulk_ids_input' }

      response '200', 'vouchers deleted' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 message: { type: :string }
               }

        let!(:records) { create_list(:voucher, 2, restaurant: restaurant) }
        let(:body) { { ids: records.map(&:public_id) } }
        run_test!
      end
    end
  end
end
