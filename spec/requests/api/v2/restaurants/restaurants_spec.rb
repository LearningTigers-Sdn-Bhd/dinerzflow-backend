# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Restaurants::Restaurants", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let!(:restaurant) { create(:restaurant, name: "Alpha Bistro") }
  let!(:feature) { create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation) }
  let!(:custom_label) { create(:custom_label, restaurant: restaurant, label: "VIP", payload: "vip") }
  let!(:assignment) { create(:restaurant_user, restaurant: restaurant, user: user, role: :owner) }

  describe "GET /api/v2/restaurants" do
    it "returns paginated restaurants in the V2 envelope", openapi: { summary: "List Restaurants", "x-access-level": "public" } do
      get "/api/v2/restaurants", headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)

      expect(json["errors"]).to be_nil
      expect(json["meta"]).to include("current_page", "total_pages", "total_count")
      expect(json["data"].first).to include(
        "id" => restaurant.public_id,
        "name" => "Alpha Bistro",
        "lifecycle_state" => "active"
      )
      expect(json["data"].first["features"]).to include(include("feature" => "table_reservation", "enabled" => true))
      expect(json["data"].first["custom_labels"]).to include(include("label" => "VIP", "payload" => "vip"))
    end

    it "filters archived restaurants by lifecycle_state", openapi: { summary: "List Restaurants", "x-access-level": "public" } do
      archived_restaurant = create(:restaurant, name: "Archived")
      archived_restaurant.archive!
      archived_restaurant.discard!

      get "/api/v2/restaurants", params: { lifecycle_state: "archived" }, headers: auth_headers

      json = JSON.parse(response.body)
      expect(json["data"].map { |record| record["id"] }).to contain_exactly(archived_restaurant.public_id)
    end
  end

  describe "GET /api/v2/restaurants/:id" do
    it "returns a restaurant by public_id", openapi: { summary: "Get Restaurant", "x-access-level": "public" } do
      get "/api/v2/restaurants/#{restaurant.public_id}", headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["data"]).to include("id" => restaurant.public_id, "name" => restaurant.name)
    end

    it "leaves out a feature that the app no longer has" do
      create(:restaurant_feature, restaurant: restaurant, feature: :surprise_mechanics).then do |old|
        # 2 was expose_api_docs, and production still has rows of it.
        RestaurantFeature.where(id: old.id).update_all("feature = 2")
      end

      [ "/api/v2/restaurants/#{restaurant.public_id}", "/api/v2/restaurants" ].each do |path|
        get path, headers: auth_headers
        record = [ JSON.parse(response.body)["data"] ].flatten.first
        expect(record["features"].map { |feature| feature["feature"] }).to eq([ "table_reservation" ])
      end
    end
  end

  describe "POST /api/v2/restaurants" do
    it "creates a restaurant with nested labels", openapi: { summary: "Create Restaurant", "x-access-level": "public" } do
      post "/api/v2/restaurants",
        params: {
          name: "New Place",
          slug: "new-place",
          timezone: "Asia/Kuala_Lumpur",
          custom_labels_attributes: [ { label: "Regular" } ]
        },
        headers: auth_headers

      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json["data"]).to include("name" => "New Place", "slug" => "new-place")
      expect(json["data"]["custom_labels"]).to include(include("label" => "Regular", "payload" => "regular"))
    end
  end

  describe "PATCH /api/v2/restaurants/:id" do
    it "updates a restaurant", openapi: { summary: "Update Restaurant", "x-access-level": "public" } do
      patch "/api/v2/restaurants/#{restaurant.public_id}",
        params: { name: "Renamed Bistro" },
        headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).dig("data", "name")).to eq("Renamed Bistro")
    end

    it "allows restaurant owners to update a restaurant" do
      owner = create(:user, role: :member)
      create(:restaurant_user, restaurant: restaurant, user: owner, role: :owner)
      owner_headers = Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, owner)

      patch "/api/v2/restaurants/#{restaurant.public_id}",
        params: { name: "Owner Renamed Bistro" },
        headers: owner_headers

      expect(response).to have_http_status(:ok)
      expect(restaurant.reload.name).to eq("Owner Renamed Bistro")
    end
  end

  describe "DELETE /api/v2/restaurants/:id" do
    it "archives the restaurant via lifecycle_state", openapi: { summary: "Delete Restaurant", description: "Soft delete/archive only. Does not permanently remove the record.", "x-access-level": "public" } do
      delete "/api/v2/restaurants/#{restaurant.public_id}", headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(restaurant.reload.lifecycle_state).to eq("archived")
      expect(restaurant).to be_discarded
      expect(JSON.parse(response.body).dig("data", "lifecycle_state")).to eq("archived")
    end

    it "forbids restaurant owners from archiving a restaurant" do
      owner = create(:user, role: :member)
      create(:restaurant_user, restaurant: restaurant, user: owner, role: :owner)
      owner_headers = Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, owner)

      delete "/api/v2/restaurants/#{restaurant.public_id}", headers: owner_headers

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "PATCH /api/v2/restaurants/bulk/lifecycle" do
    it "archives multiple restaurants", openapi: { summary: "Bulk Delete Restaurants", description: "Soft delete/archive restaurants in bulk. Does not permanently remove records.", "x-access-level": "public" } do
      other_restaurant = create(:restaurant)

      patch "/api/v2/restaurants/bulk/lifecycle",
        params: { ids: [ restaurant.public_id, other_restaurant.public_id ], lifecycle_state: "archived" },
        headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(restaurant.reload.lifecycle_state).to eq("archived")
      expect(other_restaurant.reload.lifecycle_state).to eq("archived")
    end
  end

  describe "POST /api/v2/restaurants/:id/purge" do
    it "purges a restaurant", openapi: { summary: "Permanently Delete Restaurant", "x-access-level": "system_admin" } do
      purge_restaurant = create(:restaurant)

      post "/api/v2/restaurants/#{purge_restaurant.public_id}/purge", headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(Restaurant.find_by(id: purge_restaurant.id)).to be_nil
      expect(JSON.parse(response.body)["data"]).to eq("id" => purge_restaurant.public_id, "purged" => true)
    end
  end

  describe "POST /api/v2/restaurants/bulk/purge" do
    it "purges multiple restaurants", openapi: { summary: "Bulk Permanently Delete Restaurants", "x-access-level": "system_admin" } do
      purge_restaurant = create(:restaurant)

      post "/api/v2/restaurants/bulk/purge",
        params: { ids: [ purge_restaurant.public_id ] },
        headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(Restaurant.find_by(id: purge_restaurant.id)).to be_nil
      expect(JSON.parse(response.body)["data"]).to include("id" => purge_restaurant.public_id, "purged" => true)
    end
  end

  describe "authentication" do
    it "returns unauthorized without auth" do
      get "/api/v2/restaurants"
      expect(response).to have_http_status(:unauthorized)
    end
  end
end
