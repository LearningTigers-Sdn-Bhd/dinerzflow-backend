# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V1::ApiKeys", type: :request do
  let(:user) { create(:user, password: "password123") }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({}, user) }

  describe "GET /api/v1/api_keys" do
    it "returns a list of api keys" do
      create_list(:api_key, 3, user: user)
      
      get api_v1_api_keys_path, headers: auth_headers
      
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).size).to eq(3)
    end
  end

  describe "POST /api/v1/api_keys" do
    it "creates a new api key and returns the raw token once" do
      post api_v1_api_keys_path, params: { api_key: { name: "New Key" } }, headers: auth_headers
      
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json["name"]).to eq("New Key")
      expect(json["token"]).to be_present
      expect(json["token"]).to start_with("df_sk_live_")
    end
  end

  describe "POST /api/v1/api_keys/:id/reveal" do
    let(:api_key) { create(:api_key, user: user) }

    it "reveals the token with a valid password" do
      post reveal_api_v1_api_key_path(api_key), params: { password: "password123" }, headers: auth_headers
      
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["token"]).to start_with("df_sk_live_")
    end

    it "returns unauthorized with an invalid password" do
      post reveal_api_v1_api_key_path(api_key), params: { password: "wrong_password" }, headers: auth_headers
      
      expect(response).to have_http_status(:unauthorized)
      expect(JSON.parse(response.body)["error"]).to eq("Invalid password")
    end
  end

  describe "DELETE /api/v1/api_keys/:id" do
    let(:api_key) { create(:api_key, user: user) }

    it "deletes the api key" do
      delete api_v1_api_key_path(api_key), headers: auth_headers
      
      expect(response).to have_http_status(:no_content)
      expect(ApiKey.exists?(api_key.id)).to be false
    end
  end
end
