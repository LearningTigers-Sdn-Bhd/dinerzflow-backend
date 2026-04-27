# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Users::Me", type: :request do
  let(:user) { create(:user) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({}, user) }
  let(:me_url) { "/api/v2/me" }

  describe "GET /v2/me" do
    it "returns current user data", openapi: { summary: "Get User Profile", "x-access-level": "public" } do
      get me_url, headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["data"]["email"]).to eq(user.email)
    end
  end

  describe "PATCH /v2/me" do
    it "updates user data", openapi: { summary: "Update User Profile", "x-access-level": "public" } do
      patch me_url, headers: auth_headers, params: { name: "Updated Name" }

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["data"]["name"]).to eq("Updated Name")
      expect(user.reload.name).to eq("Updated Name")
    end
  end
end
