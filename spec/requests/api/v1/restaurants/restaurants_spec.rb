# frozen_string_literal: true

require 'swagger_helper'

RSpec.describe 'Api::V1::Restaurants::Restaurants', type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:Authorization) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    "Bearer #{token}"
  end

  path '/api/v1/restaurants' do
    get 'Retrieves all restaurants' do
      tags 'Restaurants'
      produces 'application/json'
      security [ Bearer: [] ]
      parameter name: :q, in: :query, type: :string, description: 'Search by name', required: false
      parameter name: :status, in: :query, type: :string, enum: [ 'active', 'archived', 'all' ], description: 'Filter by status', required: false
      parameter name: :sort_by, in: :query, type: :string, description: 'Sort by field', required: false
      parameter name: :sort_order, in: :query, type: :string, enum: [ 'asc', 'desc' ], description: 'Sort order', required: false
      parameter name: :page, in: :query, type: :integer, description: 'Page number', required: false
      parameter name: :per_page, in: :query, type: :integer, description: 'Items per page', required: false

      response '200', 'restaurants found' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 data: { type: :array, items: { '$ref' => '#/components/schemas/restaurant' } },
                 meta: { type: :object }
               }

        let!(:records) { create_list(:restaurant, 3) }
        let!(:labels) { create(:custom_label, restaurant: records.first) }
        run_test! do |response|
          data = JSON.parse(response.body)['data']
          expect(data.first).not_to have_key('custom_labels')
        end
      end

      response '200', 'per_page is capped at max_limit' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 data: { type: :array, items: { '$ref' => '#/components/schemas/restaurant' } },
                 meta: { type: :object }
               }

        let!(:records) { create_list(:restaurant, 101) }
        let(:per_page) { 200 }

        run_test! do |response|
          json = JSON.parse(response.body)

          expect(json.dig('meta', 'per_page')).to eq(100)
          expect(json['data'].size).to eq(100)
        end
      end
    end

    post 'Creates a restaurant' do
      tags 'Restaurants'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :restaurant, in: :body, schema: { '$ref' => '#/components/schemas/restaurant_input' }

      response '201', 'restaurant created' do
        let(:restaurant) { { restaurant: { name: 'New Restaurant', slug: 'new-restaurant', custom_labels_attributes: [ { label: 'VIP' }, { label: 'Frequent' } ] } } }
        run_test! do |response|
          data = JSON.parse(response.body)['data']
          expect(data['custom_labels'].size).to eq(2)
          expect(data['custom_labels'].map { |cl| cl['label'] }).to contain_exactly('VIP', 'Frequent')
          expect(data['custom_labels'].first['payload']).to eq('vip')
        end
      end

      response '422', 'too many custom labels' do
        let(:restaurant) do
          {
            restaurant: {
              name: 'Many Labels',
              slug: 'many-labels',
              custom_labels_attributes: 11.times.map { |i| { label: "Label #{i}" } }
            }
          }
        end
        run_test!
      end

      response '422', 'duplicate custom label payloads within a restaurant' do
        let(:restaurant) do
          {
            restaurant: {
              name: 'Duplicate Labels',
              slug: 'duplicate-labels',
              custom_labels_attributes: [
                { label: 'Favorite Dish' },
                { label: 'Favorite-Dish' }
              ]
            }
          }
        end

        run_test! do |response|
          json = JSON.parse(response.body)
          expect(response).to have_http_status(:unprocessable_content)
          expect(json['success']).to eq(false)
          expect(json['errors']).to include(a_string_matching(/payload has already been taken/i))
        end
      end

      response '422', 'invalid request' do
        let(:restaurant) { { restaurant: { name: '' } } }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{id}' do
    parameter name: :id, in: :path, type: :string, description: 'public_id or slug'

    get 'Retrieves a restaurant' do
      tags 'Restaurants'
      produces 'application/json'
      security [ Bearer: [] ]

      response '200', 'restaurant found' do
        let(:record) { create(:restaurant) }
        let(:id) { record.public_id }
        run_test!
      end

      response '404', 'restaurant not found' do
        let(:id) { 'invalid' }
        run_test!
      end
    end

    patch 'Updates a restaurant' do
      tags 'Restaurants'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :restaurant_data, in: :body, schema: { '$ref' => '#/components/schemas/restaurant_input' }

      response '200', 'restaurant updated' do
        let(:record) { create(:restaurant) }
        let(:id) { record.public_id }
        let(:restaurant_data) { { restaurant: { name: 'Updated Name' } } }
        run_test!
      end
    end

    delete 'Archives a restaurant (soft delete)' do
      tags 'Restaurants'
      security [ Bearer: [] ]

      response '200', 'restaurant archived' do
        let(:record) { create(:restaurant) }
        let(:id) { record.public_id }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{id}/show_custom_labels' do
    parameter name: :id, in: :path, type: :string, description: 'public_id or slug'

    get 'Retrieves all custom labels for a restaurant' do
      tags 'Restaurants'
      produces 'application/json'
      security [ Bearer: [] ]

      response '200', 'custom labels found' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 data: {
                   type: :array,
                   items: { '$ref' => '#/components/schemas/custom_label' }
                 }
               }

        let(:record) { create(:restaurant) }
        let(:id) { record.public_id }
        let!(:labels) { create_list(:custom_label, 3, restaurant: record) }
        run_test! do |response|
          data = JSON.parse(response.body)['data']
          expect(data.size).to eq(3)
        end
      end
    end
  end

  path '/api/v1/restaurants/{id}/restore' do
    parameter name: :id, in: :path, type: :string

    patch 'Restores an archived restaurant' do
      tags 'Restaurants'
      security [ Bearer: [] ]

      response '200', 'restaurant restored' do
        let(:record) { create(:restaurant, deleted_at: Time.current) }
        let(:id) { record.public_id }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{id}/force_delete' do
    parameter name: :id, in: :path, type: :string

    delete 'Permanently deletes a restaurant' do
      tags 'Restaurants'
      security [ Bearer: [] ]

      response '200', 'restaurant deleted' do
        let(:record) { create(:restaurant) }
        let(:id) { record.public_id }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/bulk_archive' do
    post 'Bulk archives restaurants' do
      tags 'Restaurants'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :body, in: :body, schema: { '$ref' => '#/components/schemas/bulk_ids_input' }

      response '200', 'restaurants archived' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 message: { type: :string }
               }

        let!(:records) { create_list(:restaurant, 2) }
        let(:body) { { ids: records.map(&:public_id) } }
        run_test!
      end

      response '422', 'ids param missing' do
        let(:body) { { ids: [] } }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/bulk_restore' do
    post 'Bulk restores archived restaurants' do
      tags 'Restaurants'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :body, in: :body, schema: { '$ref' => '#/components/schemas/bulk_ids_input' }

      response '200', 'restaurants restored' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 message: { type: :string }
               }

        let!(:records) { create_list(:restaurant, 2, deleted_at: Time.current) }
        let(:body) { { ids: records.map(&:public_id) } }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/bulk_force_delete' do
    delete 'Permanently deletes multiple restaurants' do
      tags 'Restaurants'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :body, in: :body, schema: { '$ref' => '#/components/schemas/bulk_ids_input' }

      response '200', 'restaurants deleted' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 message: { type: :string }
               }

        let!(:records) { create_list(:restaurant, 2) }
        let(:body) { { ids: records.map(&:public_id) } }
        run_test!
      end
    end
  end
end
