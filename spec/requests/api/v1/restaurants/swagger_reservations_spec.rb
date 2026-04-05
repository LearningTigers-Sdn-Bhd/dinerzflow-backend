# frozen_string_literal: true

require 'swagger_helper'

RSpec.describe 'Api::V1::Restaurants::Reservations', type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:Authorization) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    "Bearer #{token}"
  end
  let(:restaurant) { create(:restaurant) }
  let(:restaurant_id) { restaurant.public_id }

  path '/api/v1/restaurants/{restaurant_id}/sections' do
    parameter name: :restaurant_id, in: :path, type: :string

    get 'Retrieves all sections for a restaurant' do
      tags 'Reservations - Sections'
      produces 'application/json'
      security [ Bearer: [] ]

      response '200', 'sections found' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 data: { type: :array, items: { '$ref' => '#/components/schemas/section' } }
               }

        let!(:sections) { create_list(:section, 2, restaurant: restaurant) }
        run_test!
      end
    end

    post 'Creates a section' do
      tags 'Reservations - Sections'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :section, in: :body, schema: { '$ref' => '#/components/schemas/section_input' }

      response '201', 'section created' do
        let(:section) { { section: { name: 'New Section' } } }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/sections/{id}' do
    parameter name: :restaurant_id, in: :path, type: :string
    parameter name: :id, in: :path, type: :string, description: 'Section public_id'

    patch 'Updates a section' do
      tags 'Reservations - Sections'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :section_data, in: :body, schema: { '$ref' => '#/components/schemas/section_input' }

      response '200', 'section updated' do
        let(:record) { create(:section, restaurant: restaurant) }
        let(:id) { record.public_id }
        let(:section_data) { { section: { name: 'Updated Section' } } }
        run_test!
      end
    end

    delete 'Deletes a section' do
      tags 'Reservations - Sections'
      security [ Bearer: [] ]

      response '200', 'section deleted' do
        let(:record) { create(:section, restaurant: restaurant) }
        let(:id) { record.public_id }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/sections/{section_id}/tables' do
    parameter name: :restaurant_id, in: :path, type: :string
    parameter name: :section_id, in: :path, type: :string

    get 'Retrieves all tables for a section' do
      tags 'Reservations - Tables'
      produces 'application/json'
      security [ Bearer: [] ]
      parameter name: :date, in: :query, type: :string, format: :date, description: 'Restaurant local business date (YYYY-MM-DD) used for derived table status'
      parameter name: :shift, in: :query, type: :string, enum: %w[lunch dinner], description: 'Optional shift filter (requires date)'

      response '200', 'tables found' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 data: { type: :array, items: { '$ref' => '#/components/schemas/table' } }
               }

        let(:section_record) { create(:section, restaurant: restaurant) }
        let(:section_id) { section_record.public_id }
        let(:date) { Date.current.to_s }
        let(:shift) { nil }
        let!(:tables) { create_list(:table, 2, section: section_record) }
        run_test!
      end
    end

    post 'Creates a table' do
      tags 'Reservations - Tables'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :table, in: :body, schema: { '$ref' => '#/components/schemas/table_input' }

      response '201', 'table created' do
        let(:section_record) { create(:section, restaurant: restaurant) }
        let(:section_id) { section_record.public_id }
        let(:table) { { table: { table_number: 'T1', capacity: 4, shape: 'small' } } }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/sections/{section_id}/tables/{id}' do
    parameter name: :restaurant_id, in: :path, type: :string
    parameter name: :section_id, in: :path, type: :string
    parameter name: :id, in: :path, type: :integer

    patch 'Updates a table' do
      tags 'Reservations - Tables'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :table_data, in: :body, schema: { '$ref' => '#/components/schemas/table_input' }

      response '200', 'table updated' do
        let(:section_record) { create(:section, restaurant: restaurant) }
        let(:section_id) { section_record.public_id }
        let(:record) { create(:table, section: section_record) }
        let(:id) { record.id }
        let(:table_data) { { table: { maintenance_status: true } } }
        run_test!
      end
    end

    delete 'Deletes a table' do
      tags 'Reservations - Tables'
      security [ Bearer: [] ]

      response '200', 'table deleted' do
        let(:section_record) { create(:section, restaurant: restaurant) }
        let(:section_id) { section_record.public_id }
        let(:record) { create(:table, section: section_record) }
        let(:id) { record.id }
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/reservations' do
    parameter name: :restaurant_id, in: :path, type: :string

    get 'Retrieves all reservations for a restaurant' do
      tags 'Reservations'
      produces 'application/json'
      security [ Bearer: [] ]
      parameter name: :date, in: :query, type: :string, format: :date, description: 'Restaurant local business date (YYYY-MM-DD)'
      parameter name: :section_id, in: :query, type: :string
      parameter name: :shift, in: :query, type: :string, enum: %w[lunch dinner], description: 'Optional shift filter (requires date)'

      response '200', 'reservations found' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 data: { type: :array, items: { '$ref' => '#/components/schemas/reservation' } }
               }

        let(:customer) { create(:customer, restaurant: restaurant) }
        let(:date) { Date.current.to_s }
        let(:section_id) { nil }
        let(:shift) { nil }
        let!(:reservations) { create_list(:reservation, 2, customer: customer) }
        run_test!
      end
    end

    post 'Creates a reservation' do
      tags 'Reservations'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :reservation_data, in: :body, schema: { '$ref' => '#/components/schemas/reservation_input' }

      response '201', 'reservation created' do
        let(:customer) { create(:customer, restaurant: restaurant) }
        let(:table_record) { create(:table, section: create(:section, restaurant: restaurant)) }
        let(:reservation_data) do
          {
            reservation: {
              customer_id: customer.public_id,
              party_size: 2,
              start_time: (Time.current + 1.hour).iso8601,
              end_time: (Time.current + 3.hours).iso8601,
              status: 'pending'
            },
            table_ids: [ table_record.id ]
          }
        end
        run_test!
      end
    end
  end

  path '/api/v1/restaurants/{restaurant_id}/reservations/{id}' do
    parameter name: :restaurant_id, in: :path, type: :string
    parameter name: :id, in: :path, type: :integer

    get 'Retrieves a reservation' do
      tags 'Reservations'
      produces 'application/json'
      security [ Bearer: [] ]

      response '200', 'reservation found' do
        let(:customer) { create(:customer, restaurant: restaurant) }
        let(:record) { create(:reservation, customer: customer) }
        let(:id) { record.id }
        run_test!
      end
    end

    patch 'Updates a reservation' do
      tags 'Reservations'
      consumes 'application/json'
      security [ Bearer: [] ]
      parameter name: :reservation_data, in: :body, schema: { '$ref' => '#/components/schemas/reservation_input' }

      response '200', 'reservation updated' do
        let(:customer) { create(:customer, restaurant: restaurant) }
        let(:record) { create(:reservation, customer: customer) }
        let(:id) { record.id }
        let(:reservation_data) { { reservation: { status: 'seated' } } }
        run_test!
      end
    end

    delete 'Cancels a reservation' do
      tags 'Reservations'
      security [ Bearer: [] ]

      response '200', 'reservation cancelled' do
        let(:customer) { create(:customer, restaurant: restaurant) }
        let(:record) { create(:reservation, customer: customer) }
        let(:id) { record.id }
        run_test!
      end
    end
  end
end
