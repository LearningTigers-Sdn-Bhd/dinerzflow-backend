require 'swagger_helper'

RSpec.describe 'Api::V1::Premises::Premises', type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:Authorization) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    "Bearer #{token}"
  end

  path '/api/v1/premises/premises' do
    get 'Retrieves all premises' do
      tags 'Premises'
      produces 'application/json'
      security [Bearer: []]
      parameter name: :q, in: :query, type: :string, description: 'Search by name', required: false
      parameter name: :status, in: :query, type: :string, enum: ['active', 'archived', 'all'], description: 'Filter by status', required: false
      parameter name: :sort_by, in: :query, type: :string, description: 'Sort by field', required: false
      parameter name: :sort_order, in: :query, type: :string, enum: ['asc', 'desc'], description: 'Sort order', required: false
      parameter name: :page, in: :query, type: :integer, description: 'Page number', required: false
      parameter name: :per_page, in: :query, type: :integer, description: 'Items per page', required: false

      response '200', 'premises found' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 data: { type: :array, items: { '$ref' => '#/components/schemas/premise' } },
                 meta: { type: :object }
               }

        let!(:premises) { create_list(:premise, 3) }
        run_test!
      end
    end

    post 'Creates a premise' do
      tags 'Premises'
      consumes 'application/json'
      security [Bearer: []]
      parameter name: :premise, in: :body, schema: { '$ref' => '#/components/schemas/premise_input' }

      response '201', 'premise created' do
        let(:premise) { { premise: { name: 'New Premise', slug: 'new-premise' } } }
        run_test!
      end

      response '422', 'invalid request' do
        let(:premise) { { premise: { name: '' } } }
        run_test!
      end
    end
  end

  path '/api/v1/premises/premises/{id}' do
    parameter name: :id, in: :path, type: :string, description: 'public_id or slug'

    get 'Retrieves a premise' do
      tags 'Premises'
      produces 'application/json'
      security [Bearer: []]

      response '200', 'premise found' do
        let(:record) { create(:premise) }
        let(:id) { record.public_id }
        run_test!
      end

      response '404', 'premise not found' do
        let(:id) { 'invalid' }
        run_test!
      end
    end

    patch 'Updates a premise' do
      tags 'Premises'
      consumes 'application/json'
      security [Bearer: []]
      parameter name: :premise_data, in: :body, schema: { '$ref' => '#/components/schemas/premise_input' }

      response '200', 'premise updated' do
        let(:record) { create(:premise) }
        let(:id) { record.public_id }
        let(:premise_data) { { premise: { name: 'Updated Name' } } }
        run_test!
      end
    end

    delete 'Archives a premise (soft delete)' do
      tags 'Premises'
      security [Bearer: []]

      response '200', 'premise archived' do
        let(:record) { create(:premise) }
        let(:id) { record.public_id }
        run_test!
      end
    end
  end

  path '/api/v1/premises/premises/{id}/restore' do
    parameter name: :id, in: :path, type: :string

    patch 'Restores an archived premise' do
      tags 'Premises'
      security [Bearer: []]

      response '200', 'premise restored' do
        let(:record) { create(:premise, deleted_at: Time.current) }
        let(:id) { record.public_id }
        run_test!
      end
    end
  end

  path '/api/v1/premises/premises/{id}/force_delete' do
    parameter name: :id, in: :path, type: :string

    delete 'Permanently deletes a premise' do
      tags 'Premises'
      security [Bearer: []]

      response '200', 'premise deleted' do
        let(:record) { create(:premise) }
        let(:id) { record.public_id }
        run_test!
      end
    end
  end
end
