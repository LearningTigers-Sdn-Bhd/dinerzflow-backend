# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Spreadsheet::CustomerExports", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }
  let!(:export) { create(:customer_spreadsheet_export, restaurant: restaurant, filename: "test_export.xlsx") }

  describe "GET /api/v2/spreadsheet/customer-exports" do
    it "returns list of exports with the V2 envelope", openapi: { summary: "List Customer Exports", "x-access-level": "system_admin" } do
      get "/api/v2/spreadsheet/customer-exports", params: { restaurant_id: restaurant.public_id }, headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["errors"]).to be_nil
      expect(json["data"].first).to include(
        "id" => export.id,
        "filename" => "test_export.xlsx"
      )
    end
  end

  describe "POST /api/v2/spreadsheet/customer-exports" do
    it "initiates export and returns file data", openapi: { summary: "Create Customer Export", "x-access-level": "system_admin" } do
      post "/api/v2/spreadsheet/customer-exports", 
        params: { restaurant_id: restaurant.public_id, format: "csv" }, 
        headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq("text/csv")
      expect(response.header["Content-Disposition"]).to include("attachment")
    end
  end

  describe "GET /api/v2/spreadsheet/customer-exports/:id" do
    it "downloads the export", openapi: { summary: "Download Customer Export", "x-access-level": "system_admin" } do
      get "/api/v2/spreadsheet/customer-exports/#{export.id}", 
        params: { restaurant_id: restaurant.public_id }, 
        headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(response.header["Content-Disposition"]).to include("attachment")
    end
  end
end
