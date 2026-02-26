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
      security [Bearer: []]
      parameter name: :q, in: :query, type: :string, description: 'Search by name', required: false
      parameter name: :status, in: :query, type: :string, enum: ['active', 'archived', 'all'], description: 'Filter by status', required: false
      parameter name: :sort_by, in: :query, type: :string, description: 'Sort by field', required: false
      parameter name: :sort_order, in: :query, type: :string, enum: ['asc', 'desc'], description: 'Sort order', required: false
      parameter name: :page, in: :query, type: :integer, description: 'Page number', required: false
      parameter name: :per_page, in: :query, type: :integer, description: 'Items per page', required: false

      response '200', 'restaurants found' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 data: { type: :array, items: { '$ref' => '#/components/schemas/restaurant' } },
                 meta: { type: :object }
               }

        let!(:restaurants) { create_list(:restaurant, 3) }
        run_test!
      end
    end

    post 'Creates a restaurant' do
      tags 'Restaurants'
      consumes 'application/json'
      security [Bearer: []]
      parameter name: :restaurant, in: :body, schema: { '$ref' => '#/components/schemas/restaurant_input' }

      response '201', 'restaurant created' do
        let(:restaurant) { { restaurant: { name: 'New Restaurant', slug: 'new-restaurant' } } }
        run_test!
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
      security [Bearer: []]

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
      security [Bearer: []]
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
      security [Bearer: []]

      response '200', 'restaurant archived' do
        let(:record) { create(:restaurant) }
        let(:id) { record.public_id }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{id}/restore' do
    parameter name: :id, in: :path, type: :string

    patch 'Restores an archived restaurant' do
      tags 'Restaurants'
      security [Bearer: []]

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
      security [Bearer: []]

      response '200', 'restaurant deleted' do
        let(:record) { create(:restaurant) }
        let(:id) { record.public_id }
        run_test!
      end
    end
  end
end
