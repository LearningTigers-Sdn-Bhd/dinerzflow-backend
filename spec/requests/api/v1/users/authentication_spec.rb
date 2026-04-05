# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Authentication', type: :request do
  let(:json_headers) do
    {
      'ACCEPT' => 'application/json',
      'CONTENT_TYPE' => 'application/json'
    }
  end

  describe 'POST /api/v1/auth/login' do
    let!(:user) { create(:user, email: 'login@example.com', password: 'password123', password_confirmation: 'password123') }

    it 'signs in user and dispatches jwt token and refresh token' do
      post '/api/v1/auth/login',
        params: { user: { email: user.email, password: 'password123' } }.to_json,
        headers: json_headers

      expect(response).to have_http_status(:ok)
      expect(response.headers['Authorization']).to be_present

      json_response = JSON.parse(response.body)
      expect(json_response['success']).to be true
      expect(json_response['data']['email']).to eq(user.email)
      expect(json_response['data']['refresh_token']).to be_present
      expect(user.user_sessions.count).to eq(1)
    end
  end

  describe 'DELETE /api/v1/auth/logout' do
    let!(:user) { create(:user, email: 'logout@example.com', password: 'password123', password_confirmation: 'password123') }

    it 'revokes current session when X-Refresh-Token is provided' do
      post '/api/v1/auth/login',
        params: { user: { email: user.email, password: 'password123' } }.to_json,
        headers: json_headers

      token = response.headers['Authorization']
      refresh_token = JSON.parse(response.body)['data']['refresh_token']

      expect(user.user_sessions.count).to eq(1)

      delete '/api/v1/auth/logout',
        headers: json_headers.merge('Authorization' => token, 'X-Refresh-Token' => refresh_token)

      expect(response).to have_http_status(:no_content)
      expect(user.user_sessions.count).to eq(0)
    end

    it 'revokes current session even without X-Refresh-Token (fallback to IP/UA)' do
      post '/api/v1/auth/login',
        params: { user: { email: user.email, password: 'password123' } }.to_json,
        headers: json_headers

      token = response.headers['Authorization']
      expect(user.user_sessions.count).to eq(1)

      delete '/api/v1/auth/logout',
        headers: json_headers.merge('Authorization' => token)

      expect(response).to have_http_status(:no_content)
      expect(user.user_sessions.count).to eq(0)
    end
  end
end
