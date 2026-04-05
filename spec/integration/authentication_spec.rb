# frozen_string_literal: true

require 'swagger_helper'

RSpec.describe 'Authentication API', type: :request do
  path '/api/v1/auth/login' do
    post 'Sign in' do
      tags 'Authentication'
      consumes 'application/json'
      produces 'application/json'
      parameter name: :user, in: :body, schema: { '$ref' => '#/components/schemas/login_input' }

      response '200', 'Logged in successfully' do
        schema '$ref' => '#/components/schemas/standard_response'

        let!(:existing_user) { create(:user, email: 'user@example.com', password: 'password123') }
        let(:user) { { user: { email: 'user@example.com', password: 'password123' } } }

        header 'Authorization', schema: { type: :string, description: 'JWT token' }

        run_test! do |response|
          expect(response.headers['Authorization']).to be_present
        end
      end

      response '401', 'Invalid credentials' do
        schema '$ref' => '#/components/schemas/error_response'
        let(:user) { { user: { email: 'wrong@example.com', password: 'wrongpassword' } } }
        run_test!
      end
    end
  end

  path '/api/v1/auth/logout' do
    delete 'Sign out' do
      tags 'Authentication'
      security [ Bearer: [] ]

      response '204', 'Logged out successfully' do
        let(:user) { create(:user) }
        let(:Authorization) { 'Bearer ' + Warden::JWTAuth::UserEncoder.new.call(user, :user, nil).first }

        run_test!
      end
    end
  end

  path '/api/v1/auth/register' do
    post 'Sign up' do
      tags 'Authentication'
      consumes 'application/json'
      produces 'application/json'
      parameter name: :user, in: :body, schema: { '$ref' => '#/components/schemas/register_input' }

      response '201', 'Signed up successfully' do
        schema '$ref' => '#/components/schemas/standard_response'

        let(:user) do
          {
            user: {
              email: 'new@example.com',
              password: 'password123',
              password_confirmation: 'password123',
              name: 'New User'
            }
          }
        end

        header 'Authorization', schema: { type: :string, description: 'JWT token' }

        run_test! do |response|
          expect(response.headers['Authorization']).to be_present
        end
      end

      response '422', 'Validation errors' do
        schema '$ref' => '#/components/schemas/error_response'
        let(:user) { { user: { email: '', password: 'password123' } } }
        run_test!
      end
    end
  end
end
