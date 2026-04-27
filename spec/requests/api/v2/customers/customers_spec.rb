# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Customers::Customers", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }
  let!(:customer) { create(:customer, restaurant: restaurant, name: "John Doe") }
  let!(:label) { create(:custom_label, restaurant: restaurant, label: "Favorite Dish", payload: "favorite-dish") }
  let!(:customer_label) { create(:customer_label, customer: customer, custom_label: label, value: "Nasi Lemak") }
  let!(:loyalty_point) do
    customer.customer_loyalty_point.tap do |summary|
      summary.update!(current_points: 25)
    end
  end
  let!(:review) { create(:customer_review, customer: customer, message: "Great service") }

  describe "GET /api/v2/customers" do
    it "returns customers with the V2 envelope", openapi: { summary: "List Customers", "x-access-level": "public" } do
      get "/api/v2/customers", params: { restaurant_id: restaurant.public_id }, headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["errors"]).to be_nil
      expect(json["meta"]).to include("current_page", "total_pages")
      expect(json["data"].first).to include(
        "id" => customer.public_id,
        "restaurant_id" => restaurant.public_id,
        "name" => "John Doe",
        "current_loyalty_points" => 25
      )
    end
  end

  describe "GET /api/v2/customers/:id" do
    it "returns one customer", openapi: { summary: "Get Customer", "x-access-level": "public" } do
      get "/api/v2/customers/#{customer.public_id}", headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).dig("data", "id")).to eq(customer.public_id)
    end
  end

  describe "POST /api/v2/customers" do
    it "creates a customer", openapi: { summary: "Create Customer", "x-access-level": "public" } do
      post "/api/v2/customers",
        params: { restaurant_id: restaurant.public_id, name: "Jane Doe", phone: "0123000000", email: "jane@example.com" },
        headers: auth_headers

      expect(response).to have_http_status(:created)
      expect(JSON.parse(response.body).dig("data", "name")).to eq("Jane Doe")
    end
  end

  describe "PATCH /api/v2/customers/:id" do
    it "updates a customer", openapi: { summary: "Update Customer", "x-access-level": "public" } do
      patch "/api/v2/customers/#{customer.public_id}",
        params: { name: "Johnny Doe" },
        headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(customer.reload.name).to eq("Johnny Doe")
    end
  end

  describe "DELETE /api/v2/customers/:id" do
    it "archives a customer", openapi: { summary: "Delete Customer", description: "Soft delete/archive only. Does not permanently remove the record.", "x-access-level": "public" } do
      delete "/api/v2/customers/#{customer.public_id}", headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(customer.reload.lifecycle_state).to eq("archived")
      expect(customer).to be_discarded
    end
  end

  describe "PATCH /api/v2/customers/bulk/lifecycle" do
    it "archives customers in bulk", openapi: { summary: "Bulk Delete Customers", description: "Soft delete/archive customers in bulk. Does not permanently remove records.", "x-access-level": "public" } do
      other_customer = create(:customer, restaurant: restaurant)

      patch "/api/v2/customers/bulk/lifecycle",
        params: { ids: [ customer.public_id, other_customer.public_id ], lifecycle_state: "archived" },
        headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(customer.reload.lifecycle_state).to eq("archived")
      expect(other_customer.reload.lifecycle_state).to eq("archived")
    end
  end

  describe "POST /api/v2/customers/:id/purge" do
    it "purges a customer", openapi: { summary: "Permanently Delete Customer", "x-access-level": "system_admin" } do
      post "/api/v2/customers/#{customer.public_id}/purge", headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(Customer.find_by(id: customer.id)).to be_nil
    end

    it "allows restaurant owners to purge a customer" do
      owner = create(:user, role: :member)
      create(:restaurant_user, restaurant: restaurant, user: owner, role: :owner)
      owner_headers = Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, owner)

      post "/api/v2/customers/#{customer.public_id}/purge", headers: owner_headers

      expect(response).to have_http_status(:ok)
      expect(Customer.find_by(id: customer.id)).to be_nil
    end

    it "forbids restaurant admins from purging a customer" do
      admin = create(:user, role: :member)
      create(:restaurant_user, restaurant: restaurant, user: admin, role: :admin)
      admin_headers = Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, admin)

      post "/api/v2/customers/#{customer.public_id}/purge", headers: admin_headers

      expect(response).to have_http_status(:forbidden)
      expect(Customer.find_by(id: customer.id)).to be_present
    end
  end

  describe "POST /api/v2/customers/bulk/purge" do
    it "purges customers in bulk", openapi: { summary: "Bulk Permanently Delete Customers", "x-access-level": "system_admin" } do
      other_customer = create(:customer, restaurant: restaurant)

      post "/api/v2/customers/bulk/purge", params: { ids: [ other_customer.public_id ] }, headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(Customer.find_by(id: other_customer.id)).to be_nil
    end
  end
end
