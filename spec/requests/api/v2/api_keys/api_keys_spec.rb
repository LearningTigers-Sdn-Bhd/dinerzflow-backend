# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::ApiKeys::ApiKeys", type: :request do
  let(:user) { create(:user) }
  let!(:api_key) { create(:api_key, user: user) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({}, user) }
  let(:keys_url) { "/api/v2/api_keys" }

  describe "GET /v2/api_keys" do
    it "returns list of api keys", openapi: { summary: "List API Keys", "x-access-level": "system_admin" } do
      get keys_url, headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["data"].length).to be >= 1
      expect(json["data"][0]["key_prefix"]).to be_present
    end
  end

  describe "POST /v2/api_keys" do
    it "creates a new api key", openapi: { summary: "Create API Key", "x-access-level": "system_admin" } do
      expect {
        post keys_url, headers: auth_headers, params: { name: "New Key" }
      }.to change(ApiKey, :count).by(1)

      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json["data"]["name"]).to eq("New Key")
      expect(json["data"]["raw_token"]).to be_present
    end
  end

  describe "POST /v2/api_keys/:id/reveal" do
    it "reveals the token with valid password", openapi: { summary: "Reveal API Key Token", "x-access-level": "system_admin" } do
      post "#{keys_url}/#{api_key.id}/reveal", headers: auth_headers, params: { password: "password123" }

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["data"]["token"]).to be_present
    end
  end

  describe "DELETE /v2/api_keys/:id" do
    it "purges an api key", openapi: { summary: "Delete API Key", "x-access-level": "system_admin" } do
      delete "#{keys_url}/#{api_key.id}", headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(ApiKey.find_by(id: api_key.id)).to be_nil
    end
  end
end
