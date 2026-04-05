# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Registrations', type: :request do
  let(:json_headers) do
    {
      'ACCEPT' => 'application/json',
      'CONTENT_TYPE' => 'application/json'
    }
  end

  describe 'POST /api/v1/auth/register' do
    let(:valid_attributes) do
      {
        user: {
          email: 'newuser@example.com',
          password: 'password123',
          password_confirmation: 'password123',
          name: 'New User',
          phone_number: '1234567890'
        }
      }
    end

    context 'with valid parameters' do
      it 'creates a new user and returns a JWT token and refresh token' do
        expect {
          post '/api/v1/auth/register', params: valid_attributes.to_json, headers: json_headers
        }.to change(User, :count).by(1)

        expect(response).to have_http_status(:created)
        expect(response.headers['Authorization']).to be_present

        json_response = JSON.parse(response.body)
        expect(json_response['success']).to be true
        expect(json_response['data']['email']).to eq('newuser@example.com')
        expect(json_response['data']['refresh_token']).to be_present

        # Verify UserSession is created
        expect(User.last.user_sessions.count).to eq(1)
      end
    end

    context 'with invalid parameters' do
      it 'does not create a new user' do
        expect {
          post '/api/v1/auth/register',
            params: { user: { email: '', password: 'password123' } }.to_json,
            headers: json_headers
        }.to_not change(User, :count)

        expect(response).to have_http_status(:unprocessable_content)
        json_response = JSON.parse(response.body)
        expect(json_response['success']).to be false
        expect(json_response['errors']).to be_present
      end
    end
  end
end
