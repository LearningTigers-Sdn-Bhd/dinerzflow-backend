# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Users::Refresh", type: :request do
  let(:user) { create(:user) }
  let(:user_session) { create(:user_session, user: user) }
  let(:refresh_url) { "/api/v2/auth/refresh" }

  describe "POST /v2/auth/refresh" do
    context "with valid refresh token" do
      it "returns 200 OK and a refresh token", openapi: { summary: "Refresh Access Token", "x-access-level": "public" } do
        post refresh_url, params: { refresh_token: user_session.token }

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json["data"]["refresh_token"]).to eq(user_session.token)
        # Devise-JWT should also set the Authorization header automatically on sign_in
        expect(response.headers["Authorization"]).to be_present
      end
    end

    context "with invalid refresh token" do
      it "returns 401 Unauthorized", openapi: { summary: "Refresh Access Token", "x-access-level": "public" } do
        post refresh_url, params: { refresh_token: "invalid_token" }

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end
end
