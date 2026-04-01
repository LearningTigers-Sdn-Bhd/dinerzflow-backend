# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V1::Apidocs::VoucherEndpoints", type: :request do
  let(:restaurant) { create(:restaurant) }
  let(:restaurant_id) { restaurant.public_id }

  describe "GET /api/v1/apidocs/restaurants/:restaurant_id/voucher_endpoints" do
    let(:path) { "/api/v1/apidocs/restaurants/#{restaurant_id}/voucher_endpoints" }

    context "when expose_api_docs feature is enabled" do
      before do
        create(:restaurant_feature, restaurant: restaurant, feature: :expose_api_docs)
      end

      it "returns 200 with all endpoint definitions without authentication" do
        get path

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json["success"]).to be true
        expect(json["data"]).to be_an(Array)
        expect(json["data"].first).to include("slug", "name", "category", "method", "path", "full_url")
      end
    end

    context "when expose_api_docs feature is disabled" do
      it "returns 403 forbidden" do
        get path

        expect(response).to have_http_status(:forbidden)
        json = JSON.parse(response.body)
        expect(json["success"]).to be false
        expect(json["errors"]).to include("API documentation is not exposed for this restaurant")
      end
    end

    context "when restaurant does not exist" do
      it "returns 404 not found" do
        get "/api/v1/apidocs/restaurants/non-existent-id/voucher_endpoints"

        expect(response).to have_http_status(:not_found)
        json = JSON.parse(response.body)
        expect(json["errors"]).to include("Restaurant not found")
      end
    end
  end

  describe "GET /api/v1/apidocs/restaurants/:restaurant_id/voucher_endpoints/:slug" do
    let(:valid_slug) { "vouchers-index" }
    let(:path) { "/api/v1/apidocs/restaurants/#{restaurant_id}/voucher_endpoints/#{valid_slug}" }

    context "when expose_api_docs feature is enabled" do
      before do
        create(:restaurant_feature, restaurant: restaurant, feature: :expose_api_docs)
      end

      it "returns 200 with the matching endpoint definition" do
        get path

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json["success"]).to be true
        expect(json["data"]["slug"]).to eq(valid_slug)
      end

      it "returns 404 for an unknown slug" do
        get "/api/v1/apidocs/restaurants/#{restaurant_id}/voucher_endpoints/non-existent-slug"

        expect(response).to have_http_status(:not_found)
        json = JSON.parse(response.body)
        expect(json["errors"]).to include("Endpoint not found")
      end
    end

    context "when expose_api_docs feature is disabled" do
      it "returns 403 forbidden" do
        get path

        expect(response).to have_http_status(:forbidden)
      end
    end
  end
end
