# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Tables::Management::Sections", type: :request do
  let(:restaurant) { create(:restaurant) }
  let(:user) { create(:user) }
  let!(:restaurant_user) { create(:restaurant_user, restaurant: restaurant, user: user, role: :owner) }
  let(:headers) do
    token, = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    { "Authorization" => "Bearer #{token}", "Accept" => "application/json" }
  end

  it "lists sections for the restaurant", openapi: { summary: "List Restaurant Sections", "x-access-level": "public" } do
    create_list(:section, 2, restaurant: restaurant)

    get "/api/v2/tables/management/sections", params: { restaurant_id: restaurant.public_id }, headers: headers

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)["data"].size).to eq(2)
  end

  it "creates a section", openapi: { summary: "Create Restaurant Section", "x-access-level": "public" } do
    post "/api/v2/tables/management/sections",
      params: { restaurant_id: restaurant.public_id, name: "Terrace" },
      headers: headers

    expect(response).to have_http_status(:created)
    expect(JSON.parse(response.body).dig("data", "name")).to eq("Terrace")
  end

  it "updates a section by public_id", openapi: { summary: "Update Restaurant Section", "x-access-level": "public" } do
    section = create(:section, restaurant: restaurant)

    patch "/api/v2/tables/management/sections/#{section.public_id}",
      params: { restaurant_id: restaurant.public_id, width: 1200, height: 800 },
      headers: headers

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).dig("data", "width")).to eq(1200)
  end

  it "deletes a section", openapi: { summary: "Delete Restaurant Section", "x-access-level": "public" } do
    section = create(:section, restaurant: restaurant)

    delete "/api/v2/tables/management/sections/#{section.public_id}", params: { restaurant_id: restaurant.public_id }, headers: headers

    expect(response).to have_http_status(:ok)
    expect(Section.find_by(id: section.id)).to be_nil
  end
end
