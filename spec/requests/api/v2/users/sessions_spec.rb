# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Users::Sessions", type: :request do
  let(:user) { create(:user, password: "password123") }
  let(:login_url) { "/api/v2/auth/login" }
  let(:logout_url) { "/api/v2/auth/logout" }
  let(:headers) { { "Accept" => "application/json" } }

  describe "POST /v2/auth/login" do
    context "with valid credentials" do
      it "returns 200 OK with user data and refresh token", openapi: { summary: "User Login", "x-access-level": "public" } do
        post login_url, params: { email: user.email, password: "password123" }, headers: headers

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json["data"]["email"]).to eq(user.email)
        expect(json["data"]["refresh_token"]).to be_present
        expect(json["errors"]).to be_nil
      end
    end

    context "with invalid credentials" do
      it "returns 401 Unauthorized", openapi: { summary: "User Login", "x-access-level": "public" } do
        post login_url, params: { email: user.email, password: "wrong_password" }, headers: headers

        expect(response).to have_http_status(:unauthorized)
        json = JSON.parse(response.body)
        expect(json["data"]).to be_nil
        expect(json["errors"]).to be_present
      end
    end
  end

  describe "DELETE /v2/auth/logout" do
    let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({}, user) }

    it "returns 204 No Content", openapi: { summary: "User Logout", "x-access-level": "public" } do
      delete logout_url, headers: auth_headers
      expect(response).to have_http_status(:no_content)
    end
  end
end
