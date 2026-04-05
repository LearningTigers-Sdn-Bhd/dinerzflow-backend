# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Profile Images', type: :request do
  let(:user) { create(:user) }
  let(:json_headers) do
    {
      'ACCEPT' => 'application/json',
      'CONTENT_TYPE' => 'application/json'
    }
  end

  # Helper to get auth headers
  def auth_headers(user)
    post '/api/v1/auth/login',
      params: { user: { email: user.email, password: user.password } }.to_json,
      headers: json_headers
    { 'Authorization' => response.headers['Authorization'] }.merge(json_headers)
  end

  describe 'PATCH /api/v1/auth/profile_image' do
    let(:image_token) { SecureRandom.uuid }

    it 'updates the user profile image' do
      patch '/api/v1/auth/profile_image',
        params: { image_token: image_token }.to_json,
        headers: auth_headers(user)

      expect(response).to have_http_status(:ok)
      expect(user.reload.image.image_token).to eq(image_token)

      json_response = JSON.parse(response.body)
      expect(json_response['success']).to be true
      expect(json_response['data']['image_token']).to eq(image_token)
    end

    it 'returns the image_token in the /auth/me payload' do
      user.create_image(image_token: image_token)

      get '/api/v1/auth/me', headers: auth_headers(user)

      json_response = JSON.parse(response.body)
      expect(json_response['data']['image_token']).to eq(image_token)
    end
  end
end
