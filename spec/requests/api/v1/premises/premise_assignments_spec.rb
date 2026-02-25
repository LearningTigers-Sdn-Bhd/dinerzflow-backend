require 'swagger_helper'

RSpec.describe 'Api::V1::Premises::PremiseAssignments', type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:Authorization) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    "Bearer #{token}"
  end

  path '/api/v1/premises/premise_assignments' do
    get 'Retrieves all premise assignments' do
      tags 'Premise Assignments'
      produces 'application/json'
      security [Bearer: []]
      parameter name: :premise_id, in: :query, type: :integer, description: 'Filter by premise', required: false
      parameter name: :q, in: :query, type: :string, description: 'Search by user name or email', required: false
      parameter name: :sort_by, in: :query, type: :string, description: 'Sort by field', required: false
      parameter name: :sort_order, in: :query, type: :string, enum: ['asc', 'desc'], description: 'Sort order', required: false
      parameter name: :page, in: :query, type: :integer, description: 'Page number', required: false
      parameter name: :per_page, in: :query, type: :integer, description: 'Items per page', required: false

      response '200', 'assignments found' do
        schema type: :object,
               properties: {
                 success: { type: :boolean },
                 data: { type: :array, items: { '$ref' => '#/components/schemas/premise_assignment' } },
                 meta: { type: :object }
               }

        let!(:assignments) { create_list(:premise_user, 3) }
        run_test!
      end
    end

    post 'Assigns a user to a premise' do
      tags 'Premise Assignments'
      consumes 'application/json'
      security [Bearer: []]
      parameter name: :premise_assignment, in: :body, schema: { '$ref' => '#/components/schemas/premise_assignment_input' }

      response '201', 'assignment created' do
        let(:other_user) { create(:user) }
        let(:premise) { create(:premise) }
        let(:premise_assignment) { { premise_assignment: { premise_id: premise.id, user_id: other_user.id, role: 'member' } } }
        run_test!
      end
    end
  end

  path '/api/v1/premises/premise_assignments/{id}' do
    parameter name: :id, in: :path, type: :integer

    get 'Retrieves an assignment' do
      tags 'Premise Assignments'
      produces 'application/json'
      security [Bearer: []]

      response '200', 'assignment found' do
        let(:assignment) { create(:premise_user) }
        let(:id) { assignment.id }
        run_test!
      end

      response '404', 'assignment not found' do
        let(:id) { 0 }
        run_test!
      end
    end

    patch 'Updates an assignment' do
      tags 'Premise Assignments'
      consumes 'application/json'
      security [Bearer: []]
      parameter name: :assignment_data, in: :body, schema: { '$ref' => '#/components/schemas/premise_assignment_input' }

      response '200', 'assignment updated' do
        let(:assignment) { create(:premise_user) }
        let(:id) { assignment.id }
        let(:assignment_data) { { premise_assignment: { role: 'admin' } } }
        run_test!
      end
    end

    delete 'Removes an assignment' do
      tags 'Premise Assignments'
      security [Bearer: []]

      response '200', 'assignment removed' do
        let(:assignment) { create(:premise_user) }
        let(:id) { assignment.id }
        run_test!
      end
    end
  end
end
