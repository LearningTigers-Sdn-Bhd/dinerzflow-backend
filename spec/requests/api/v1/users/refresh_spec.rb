# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Token Refresh', type: :request do
  let(:json_headers) do
    {
      'ACCEPT' => 'application/json',
      'CONTENT_TYPE' => 'application/json'
    }
  end

  describe 'POST /api/v1/auth/refresh' do
    let(:user) { create(:user) }
    let!(:user_session) { create(:user_session, user: user) }

    context 'with valid refresh token' do
      it 'returns a new JWT token' do
        post '/api/v1/auth/refresh',
          params: { refresh_token: user_session.token }.to_json,
          headers: json_headers

        expect(response).to have_http_status(:ok)
        expect(response.headers['Authorization']).to be_present

        json_response = JSON.parse(response.body)
        expect(json_response['success']).to be true
        expect(json_response['data']['refresh_token']).to eq(user_session.token)

        user_session.reload
        expect(user_session.last_active_at).to be_within(1.second).of(Time.current)
      end
    end

    context 'with invalid refresh token' do
      it 'returns unauthorized' do
        post '/api/v1/auth/refresh',
          params: { refresh_token: 'invalid_token' }.to_json,
          headers: json_headers

        expect(response).to have_http_status(:unauthorized)
        json_response = JSON.parse(response.body)
        expect(json_response['success']).to be false
      end
    end

    context 'with expired refresh token' do
      let!(:expired_session) { create(:user_session, user: user, expires_at: 1.day.ago) }

      it 'returns unauthorized' do
        post '/api/v1/auth/refresh',
          params: { refresh_token: expired_session.token }.to_json,
          headers: json_headers

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end
end
