# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Users::Registrations", type: :request do
  let(:registration_url) { "/api/v2/auth/register" }

  describe "POST /v2/auth/register" do
    let(:valid_params) do
      {
        email: "newuser@example.com",
        password: "password123",
        password_confirmation: "password123",
        name: "New User",
        phone_number: "0123456789"
      }
    end

    context "with valid params" do
      it "creates a new user and returns 201 Created", openapi: { summary: "User Registration", "x-access-level": "system_admin" } do
        expect {
          post registration_url, params: valid_params
        }.to change(User, :count).by(1)

        expect(response).to have_http_status(:created)
        json = JSON.parse(response.body)
        expect(json["data"]["email"]).to eq("newuser@example.com")
        expect(json["data"]["refresh_token"]).to be_present
      end
    end

    context "with invalid params" do
      it "returns 422 Unprocessable Entity", openapi: { summary: "User Registration", "x-access-level": "system_admin" } do
        post registration_url, params: { email: "" }

        expect(response).to have_http_status(:unprocessable_content)
        json = JSON.parse(response.body)
        expect(json["errors"]).to be_present
      end
    end
  end
end
