# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Customers::Labels", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }
  let(:customer) { create(:customer, restaurant: restaurant) }
  let(:custom_label) { create(:custom_label, restaurant: restaurant, label: "Favorite Dish", payload: "favorite-dish") }

  it "assigns a label to a customer", openapi: { summary: "Assign Label to Customer", "x-access-level": "public" } do
    put "/api/v2/customers/#{customer.public_id}/labels/#{custom_label.id}",
      params: { value: "Nasi Lemak" },
      headers: auth_headers

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).dig("data", "value")).to eq("Nasi Lemak")
  end

  it "removes a label from a customer", openapi: { summary: "Remove Label from Customer", "x-access-level": "public" } do
    create(:customer_label, customer: customer, custom_label: custom_label, value: "Nasi Lemak")

    delete "/api/v2/customers/#{customer.public_id}/labels/#{custom_label.id}", headers: auth_headers

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)["data"]).to eq("custom_label_id" => custom_label.id, "removed" => true)
  end
end
