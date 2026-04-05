# frozen_string_literal: true

require 'swagger_helper'

RSpec.describe 'Api::V1::Restaurants::Customers', type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:Authorization) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    "Bearer #{token}"
  end
  let(:restaurant) { create(:restaurant) }
  let(:restaurant_id) { restaurant.public_id }

  path '/api/v1/restaurants/{restaurant_id}/customers' do
    parameter name: :restaurant_id, in: :path, type: :string, description: 'Restaurant public_id'

    get 'Retrieves all customers for a restaurant' do
      tags 'Customers'
      produces 'application/json'
      security [ Bearer: [] ]
      parameter name: :q, in: :query, type: :string, description: 'Search by email or phone', required: false
      parameter name: :status, in: :query, type: :string, enum: [ 'active', 'archived', 'all' ], description: 'Filter by status', required: false
      parameter name: :gender, in: :query, type: :string, enum: [ 'male', 'female', 'other' ], description: 'Filter by gender', required: false
      parameter name: :sort_by, in: :query, type: :string, description: 'Sort by field', required: false
      parameter name: :sort_order, in: :query, type: :string, enum: [ 'asc', 'desc' ], description: 'Sort order', required: false
      parameter name: :page, in: :query, type: :integer, description: 'Page number', required: false
      parameter name: :per_page, in: :query, type: :integer, description: 'Items per page', required: false
      parameter name: :formOnly, in: :query, type: :boolean, description: 'Return active customers only for form fields (no pagination, alphabetical, limited fields)', required: false

      response '200', 'customers found' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 data: { type: :array, items: { '$ref' => '#/components/schemas/customer' } },
                 meta: { type: :object }
               }

        let!(:customers) { create_list(:customer, 3, restaurant: restaurant) }
        run_test!
      end
    end

    post 'Creates a customer' do
      tags 'Customers'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :customer, in: :body, schema: { '$ref' => '#/components/schemas/customer_input' }

      response '201', 'customer created' do
        let(:customer) { { customer: { name: 'John Doe', email: 'new@example.com', phone: '0123456789', gender: 'male', age: 25 } } }
        run_test!
      end

      response '422', 'invalid request' do
        schema '$ref' => '#/components/schemas/error_response'
        let(:customer) { { customer: { email: 'not-an-email', gender: 'unknown' } } }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/customers/{id}' do
    parameter name: :restaurant_id, in: :path, type: :string
    parameter name: :id, in: :path, type: :string, description: 'Customer public_id'

    get 'Retrieves a customer' do
      tags 'Customers'
      produces 'application/json'
      security [ Bearer: [] ]

      response '200', 'customer found' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 data: { '$ref' => '#/components/schemas/customer' }
               }

        let(:record) { create(:customer, restaurant: restaurant) }
        let(:id) { record.public_id }
        run_test!
      end

      response '404', 'customer not found' do
        schema '$ref' => '#/components/schemas/error_response'
        let(:id) { 'nonexistent' }
        run_test!
      end
    end

    patch 'Updates a customer' do
      tags 'Customers'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :customer_data, in: :body, schema: { '$ref' => '#/components/schemas/customer_input' }

      response '200', 'customer updated' do
        let(:record) { create(:customer, restaurant: restaurant) }
        let(:id) { record.public_id }
        let(:customer_data) { { customer: { age: 30 } } }
        run_test!
      end
    end

    delete 'Archives a customer (soft delete)' do
      tags 'Customers'
      security [ Bearer: [] ]

      response '200', 'customer archived' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 message: { type: :string }
               }

        let(:record) { create(:customer, restaurant: restaurant) }
        let(:id) { record.public_id }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/customers/{id}/restore' do
    parameter name: :restaurant_id, in: :path, type: :string
    parameter name: :id, in: :path, type: :string

    patch 'Restores an archived customer' do
      tags 'Customers'
      security [ Bearer: [] ]

      response '200', 'customer restored' do
        let(:record) { create(:customer, :archived, restaurant: restaurant) }
        let(:id) { record.public_id }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/customers/{id}/force_delete' do
    parameter name: :restaurant_id, in: :path, type: :string
    parameter name: :id, in: :path, type: :string

    delete 'Permanently deletes a customer' do
      tags 'Customers'
      security [ Bearer: [] ]

      response '200', 'customer deleted' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 message: { type: :string }
               }

        let(:record) { create(:customer, restaurant: restaurant) }
        let(:id) { record.public_id }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/customers/bulk_archive' do
    parameter name: :restaurant_id, in: :path, type: :string

    post 'Bulk archives customers' do
      tags 'Customers'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :body, in: :body, schema: { '$ref' => '#/components/schemas/bulk_ids_input' }

      response '200', 'customers archived' do
        schema '$ref' => '#/components/schemas/bulk_action_response'

        let(:customers) { create_list(:customer, 2, restaurant: restaurant) }
        let(:body) { { ids: customers.map(&:public_id) } }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/customers/bulk_restore' do
    parameter name: :restaurant_id, in: :path, type: :string

    post 'Bulk restores customers' do
      tags 'Customers'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :body, in: :body, schema: { '$ref' => '#/components/schemas/bulk_ids_input' }

      response '200', 'customers restored' do
        schema '$ref' => '#/components/schemas/bulk_action_response'

        let(:customers) { create_list(:customer, 2, :archived, restaurant: restaurant) }
        let(:body) { { ids: customers.map(&:public_id) } }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/customers/bulk_force_delete' do
    parameter name: :restaurant_id, in: :path, type: :string

    delete 'Bulk permanently deletes customers' do
      tags 'Customers'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :body, in: :body, schema: { '$ref' => '#/components/schemas/bulk_ids_input' }

      response '200', 'customers deleted' do
        schema '$ref' => '#/components/schemas/bulk_action_response'

        let(:customers) { create_list(:customer, 2, restaurant: restaurant) }
        let(:body) { { ids: customers.map(&:public_id) } }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/customers/{id}/assign_label' do
    parameter name: :restaurant_id, in: :path, type: :string
    parameter name: :id, in: :path, type: :string, description: 'Customer public_id'

    post 'Assigns or updates a custom label value for a customer' do
      tags 'Customers'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :body, in: :body, schema: { '$ref' => '#/components/schemas/customer_label_input' }

      response '200', 'label assigned' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 data: { '$ref' => '#/components/schemas/customer_label' }
               }

        let(:record) { create(:customer, restaurant: restaurant) }
        let(:id) { record.public_id }
        let(:custom_label) { create(:custom_label, restaurant: restaurant) }
        let(:body) { { custom_label_id: custom_label.id, value: 'Nasi Lemak' } }
        run_test!
      end

      response '404', 'custom label not found' do
        schema '$ref' => '#/components/schemas/error_response'
        let(:record) { create(:customer, restaurant: restaurant) }
        let(:id) { record.public_id }
        let(:body) { { custom_label_id: 99999, value: 'x' } }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/customers/{id}/remove_label' do
    parameter name: :restaurant_id, in: :path, type: :string
    parameter name: :id, in: :path, type: :string, description: 'Customer public_id'

    delete 'Removes a custom label value from a customer' do
      tags 'Customers'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :body, in: :body, schema: {
        type: :object,
        properties: { custom_label_id: { type: :integer } },
        required: [ 'custom_label_id' ]
      }

      response '200', 'label removed' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 message: { type: :string }
               }

        let(:record) { create(:customer, restaurant: restaurant) }
        let(:id) { record.public_id }
        let(:custom_label) { create(:custom_label, restaurant: restaurant) }
        let!(:customer_label) { create(:customer_label, customer: record, custom_label: custom_label) }
        let(:body) { { custom_label_id: custom_label.id } }
        run_test!
      end
    end
  end
end
