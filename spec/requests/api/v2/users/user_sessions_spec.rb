# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Users::UserSessions", type: :request do
  let(:user) { create(:user) }
  let!(:user_session) { create(:user_session, user: user) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({}, user) }
  let(:sessions_url) { "/api/v2/me/sessions" }

  describe "GET /v2/me/sessions" do
    it "returns list of user sessions", openapi: { summary: "List Active User Sessions", "x-access-level": "public" } do
      get sessions_url, headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["data"].length).to be >= 1
      expect(json["data"][0]["token"]).to be_present
    end
  end

  describe "DELETE /v2/me/sessions/:id" do
    it "revokes a session", openapi: { summary: "Revoke User Session", "x-access-level": "public" } do
      delete "#{sessions_url}/#{user_session.id}", headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(UserSession.find_by(id: user_session.id)).to be_nil
    end
  end
end
