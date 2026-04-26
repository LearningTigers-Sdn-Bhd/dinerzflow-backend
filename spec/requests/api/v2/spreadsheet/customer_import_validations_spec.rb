# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Spreadsheet::CustomerImportValidations", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }

  describe "POST /api/v2/spreadsheet/customer-imports/validations" do
    it "returns error if file is missing" do
      post "/api/v2/spreadsheet/customer-imports/validations", 
        params: { restaurant_id: restaurant.public_id }, 
        headers: auth_headers

      expect(response).to have_http_status(:unprocessable_content)
      json = JSON.parse(response.body)
      expect(json["errors"]).not_to be_nil
    end

    it "validates the uploaded file", openapi: { summary: "Validate Customer Import File", "x-access-level": "system_admin" } do
      file = fixture_file_upload("customers_import.csv", "text/csv")
      
      # Mock the service since we don't want to rely on the actual file content parsing here
      allow_any_instance_of(::Customers::ImportService).to receive(:parse).and_return([ { "Name" => "John Doe" } ])
      allow_any_instance_of(::Customers::ImportService).to receive(:validate).and_return({ "new_entries" => [ { "data" => { "Name" => "John Doe" } } ] })

      post "/api/v2/spreadsheet/customer-imports/validations", 
        params: { restaurant_id: restaurant.public_id, file: file }, 
        headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["data"]["new_entries"]).not_to be_empty
    end
  end
end
