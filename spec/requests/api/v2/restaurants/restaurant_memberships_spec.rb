# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Restaurants::RestaurantMemberships", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }
  let(:member_user) { create(:user, role: :member) }
  let!(:membership) { create(:restaurant_user, restaurant: restaurant, user: member_user, role: :member) }

  describe "GET /api/v2/restaurant_memberships" do
    it "returns memberships with restaurant_id filter", openapi: { summary: "List Restaurant Memberships", "x-access-level": "public" } do
      get "/api/v2/restaurant_memberships", params: { restaurant_id: restaurant.public_id }, headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["meta"]).to include("current_page", "total_pages")
      expect(json["data"].first).to include(
        "id" => membership.id,
        "restaurant_id" => restaurant.public_id,
        "user_id" => member_user.id,
        "role" => "member"
      )
    end
  end

  describe "GET /api/v2/restaurant_memberships/:id" do
    it "returns the membership", openapi: { summary: "Get Restaurant Membership", "x-access-level": "public" } do
      get "/api/v2/restaurant_memberships/#{membership.id}", headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).dig("data", "id")).to eq(membership.id)
    end
  end

  describe "POST /api/v2/restaurant_memberships" do
    it "creates a membership for an existing user", openapi: { summary: "Create Restaurant Membership", "x-access-level": "public" } do
      existing_user = create(:user, role: :member)

      post "/api/v2/restaurant_memberships",
        params: {
          restaurant_id: restaurant.public_id,
          email: existing_user.email,
          role: "admin"
        },
        headers: auth_headers

      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json.dig("data", "restaurant_id")).to eq(restaurant.public_id)
      expect(json.dig("data", "user_id")).to eq(existing_user.id)
      expect(json.dig("data", "role")).to eq("admin")
    end
  end

  describe "PATCH /api/v2/restaurant_memberships/:id" do
    it "updates the membership role", openapi: { summary: "Update Restaurant Membership Role", "x-access-level": "public" } do
      patch "/api/v2/restaurant_memberships/#{membership.id}",
        params: { role: "admin" },
        headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(membership.reload.role).to eq("admin")
    end
  end

  describe "DELETE /api/v2/restaurant_memberships/:id" do
    it "deletes the membership", openapi: { summary: "Delete Restaurant Membership", "x-access-level": "public" } do
      delete "/api/v2/restaurant_memberships/#{membership.id}", headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(RestaurantUser.find_by(id: membership.id)).to be_nil
      expect(JSON.parse(response.body)["data"]).to eq("id" => membership.id, "deleted" => true)
    end

    it "forbids restaurant admins from deleting admin memberships" do
      acting_admin = create(:user, role: :member)
      target_admin = create(:user, role: :member)
      create(:restaurant_user, restaurant: restaurant, user: acting_admin, role: :admin)
      admin_membership = create(:restaurant_user, restaurant: restaurant, user: target_admin, role: :admin)
      acting_admin_headers = Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, acting_admin)

      delete "/api/v2/restaurant_memberships/#{admin_membership.id}", headers: acting_admin_headers

      expect(response).to have_http_status(:forbidden)
      expect(RestaurantUser.find_by(id: admin_membership.id)).to be_present
    end
  end
end
