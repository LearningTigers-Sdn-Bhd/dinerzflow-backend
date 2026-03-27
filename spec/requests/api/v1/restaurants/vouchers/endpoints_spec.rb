# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V1::Restaurants::Vouchers::Endpoints", type: :request do
  let(:owner_user) { create(:user, role: :member) }
  let(:member_user) { create(:user, role: :member) }
  let(:admin_user) { create(:user, role: :admin) }
  let(:restaurant) { create(:restaurant) }
  let!(:owner_assignment) { create(:restaurant_user, user: owner_user, restaurant: restaurant, role: :owner) }
  let!(:member_assignment) { create(:restaurant_user, user: member_user, restaurant: restaurant, role: :member) }
  let(:restaurant_id) { restaurant.public_id }

  def jwt_for(user)
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    "Bearer #{token}"
  end

  describe "GET /api/v1/restaurants/:restaurant_id/vouchers/endpoints" do
    let(:path) { "/api/v1/restaurants/#{restaurant_id}/vouchers/endpoints" }

    context "when authenticated as restaurant owner" do
      it "returns 200 with all endpoint definitions" do
        get path, headers: { "Authorization" => jwt_for(owner_user) }

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json["success"]).to be true
        expect(json["data"]).to be_an(Array)
        expect(json["data"].length).to eq(15)
        expect(json["data"].first).to include("slug", "name", "category", "method", "path", "full_url")
      end

      it "returns endpoints from all three categories" do
        get path, headers: { "Authorization" => jwt_for(owner_user) }

        json = JSON.parse(response.body)
        categories = json["data"].map { |ep| ep["category"] }.uniq.sort
        expect(categories).to eq(%w[basic distributions redeems])
      end
    end

    context "when authenticated as system admin" do
      it "returns 200 with all endpoint definitions" do
        get path, headers: { "Authorization" => jwt_for(admin_user) }

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json["success"]).to be true
        expect(json["data"]).to be_an(Array)
      end
    end

    context "when authenticated as a non-owner restaurant member" do
      it "returns 403 forbidden" do
        get path, headers: { "Authorization" => jwt_for(member_user) }

        expect(response).to have_http_status(:forbidden)
      end
    end

    context "when unauthenticated" do
      it "returns 401 unauthorized" do
        get path

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe "GET /api/v1/restaurants/:restaurant_id/vouchers/endpoints/:slug" do
    let(:valid_slug) { "vouchers-index" }
    let(:path) { "/api/v1/restaurants/#{restaurant_id}/vouchers/endpoints/#{valid_slug}" }

    context "when authenticated as restaurant owner" do
      it "returns 200 with the matching endpoint definition" do
        get path, headers: { "Authorization" => jwt_for(owner_user) }

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json["success"]).to be true
        expect(json["data"]["slug"]).to eq(valid_slug)
        expect(json["data"]["category"]).to eq("basic")
        expect(json["data"]).to include("full_url")
      end

      it "returns 404 for an unknown slug" do
        get "/api/v1/restaurants/#{restaurant_id}/vouchers/endpoints/non-existent-slug",
            headers: { "Authorization" => jwt_for(owner_user) }

        expect(response).to have_http_status(:not_found)
        json = JSON.parse(response.body)
        expect(json["errors"]).to include("Endpoint not found")
      end
    end

    context "when authenticated as system admin" do
      it "returns 200 with the matching endpoint definition" do
        get path, headers: { "Authorization" => jwt_for(admin_user) }

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json["data"]["slug"]).to eq(valid_slug)
      end
    end

    context "when authenticated as a non-owner restaurant member" do
      it "returns 403 forbidden" do
        get path, headers: { "Authorization" => jwt_for(member_user) }

        expect(response).to have_http_status(:forbidden)
      end
    end

    context "when unauthenticated" do
      it "returns 401 unauthorized" do
        get path

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe "excluded endpoints" do
    it "does not include bulk_toggle_public in the definitions" do
      get "/api/v1/restaurants/#{restaurant_id}/vouchers/endpoints",
          headers: { "Authorization" => jwt_for(owner_user) }

      json = JSON.parse(response.body)
      slugs = json["data"].map { |ep| ep["slug"] }
      expect(slugs).not_to include("vouchers-bulk-toggle-public")
    end

    it "does not include customer_vouchers in the definitions" do
      get "/api/v1/restaurants/#{restaurant_id}/vouchers/endpoints",
          headers: { "Authorization" => jwt_for(owner_user) }

      json = JSON.parse(response.body)
      slugs = json["data"].map { |ep| ep["slug"] }
      expect(slugs).not_to include("vouchers-customer-vouchers")
    end

    it "does not include ownership in the definitions" do
      get "/api/v1/restaurants/#{restaurant_id}/vouchers/endpoints",
          headers: { "Authorization" => jwt_for(owner_user) }

      json = JSON.parse(response.body)
      slugs = json["data"].map { |ep| ep["slug"] }
      expect(slugs).not_to include("vouchers-ownership")
    end

    it "does not include analytics in the definitions" do
      get "/api/v1/restaurants/#{restaurant_id}/vouchers/endpoints",
          headers: { "Authorization" => jwt_for(owner_user) }

      json = JSON.parse(response.body)
      slugs = json["data"].map { |ep| ep["slug"] }
      expect(slugs).not_to include("vouchers-analytics")
    end
  end
end
