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
    let(:file) { fixture_file_upload(Rails.root.join('spec/fixtures/files/test_image.png'), 'image/png') }

    it 'updates the user profile image' do
      patch '/api/v1/auth/profile_image',
        params: { image: file },
        headers: auth_headers(user).except('CONTENT_TYPE')

      expect(response).to have_http_status(:ok)
      expect(user.reload.image).to be_attached

      json_response = JSON.parse(response.body)
      expect(json_response['success']).to be true
      expect(json_response['data']['image_url']).to be_present
    end

    it 'returns the image_url in the /auth/me payload' do
      user.image.attach(file)

      get '/api/v1/auth/me', headers: auth_headers(user)

      json_response = JSON.parse(response.body)
      expect(json_response['data']['image_url']).to be_present
    end
  end
end
