# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Restaurants::Members", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }
  let!(:existing_member) { create(:user, role: :member, name: "Member One", email: "member1@example.com") }

  describe "GET /api/v2/restaurants/:restaurant_id/available-users" do
    it "lists unassigned member users", openapi: { summary: "List Users Available for Assignment", "x-access-level": "public" } do
      get "/api/v2/restaurants/#{restaurant.public_id}/available-users", headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["data"]).to include(include("id" => existing_member.id, "email" => "member1@example.com"))
    end
  end

  describe "POST /api/v2/restaurants/:restaurant_id/members" do
    it "creates a new member and membership", openapi: { summary: "Create User and Assign to Restaurant", "x-access-level": "public" } do
      post "/api/v2/restaurants/#{restaurant.public_id}/members",
        params: {
          email: "newmember@example.com",
          password: "password123",
          password_confirmation: "password123",
          name: "New Member",
          phone_number: "0123000000",
          role: "member"
        },
        headers: auth_headers

      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json.dig("data", "restaurant_id")).to eq(restaurant.public_id)
      expect(json.dig("data", "user", "email")).to eq("newmember@example.com")
      expect(json.dig("data", "role")).to eq("member")
    end
  end
end
