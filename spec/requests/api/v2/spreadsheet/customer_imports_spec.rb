# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Spreadsheet::CustomerImports", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }

  describe "POST /api/v2/spreadsheet/customer-imports" do
    let(:params) do
      {
        restaurant_id: restaurant.public_id,
        action_type: "save_all",
        new_entries: [
          { data: { "Name" => "John Doe", "Email" => "john@example.com", "Phone" => "0123456789" } }
        ]
      }
    end

    it "imports customers and returns success with counts", openapi: { summary: "Import Customers", "x-access-level": "system_admin" } do
      post "/api/v2/spreadsheet/customer-imports", 
        params: params, 
        headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["data"]["success"]).to be true
      expect(json["data"]["created_count"]).to eq(1)
      
      expect(restaurant.customers.find_by(name: "John Doe")).not_to be_nil
    end
  end
end
