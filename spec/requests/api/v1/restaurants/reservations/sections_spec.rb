# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Api::V1::Restaurants::Reservations::Sections", type: :request do
  let(:restaurant) { create(:restaurant) }
  let(:user) { create(:user) }
  let!(:restaurant_user) { create(:restaurant_user, restaurant: restaurant, user: user, role: :owner) }

  let(:headers) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    { 'Authorization' => "Bearer #{token}", 'Accept' => 'application/json' }
  end

  describe "GET /api/v1/restaurants/:restaurant_id/sections" do
    let!(:sections) { create_list(:section, 3, restaurant: restaurant) }

    it "returns all sections for the restaurant" do
      get "/api/v1/restaurants/#{restaurant.public_id}/sections", headers: headers
      expect(response).to have_http_status(:success)
      data = JSON.parse(response.body)['data']
      expect(data.size).to eq(3)
    end

    it "includes width and height in response" do
      get "/api/v1/restaurants/#{restaurant.public_id}/sections", headers: headers
      data = JSON.parse(response.body)['data'].first
      expect(data).to have_key('width')
      expect(data).to have_key('height')
      expect(data['width']).to be_a(Integer)
      expect(data['height']).to be_a(Integer)
    end
  end

  describe "POST /api/v1/restaurants/:restaurant_id/sections" do
    let(:valid_params) { { section: { name: "Terrace" } } }

    it "creates a new section" do
      expect {
        post "/api/v1/restaurants/#{restaurant.public_id}/sections", params: valid_params, headers: headers
      }.to change(Section, :count).by(1)
      expect(response).to have_http_status(:created)
    end

    it "creates section with default dimensions" do
      post "/api/v1/restaurants/#{restaurant.public_id}/sections", params: valid_params, headers: headers
      data = JSON.parse(response.body)['data']
      expect(data['width']).to eq(800)
      expect(data['height']).to eq(600)
    end

    it "creates section with custom dimensions" do
      custom_params = { section: { name: "Custom Section", width: 1000, height: 700 } }
      post "/api/v1/restaurants/#{restaurant.public_id}/sections", params: custom_params, headers: headers
      data = JSON.parse(response.body)['data']
      expect(data['width']).to eq(1000)
      expect(data['height']).to eq(700)
    end
  end

  describe "PATCH /api/v1/restaurants/:restaurant_id/sections/:id" do
    let(:section) { create(:section, restaurant: restaurant) }
    let(:update_params) { { section: { name: "Updated Name" } } }

    it "updates the section" do
      patch "/api/v1/restaurants/#{restaurant.public_id}/sections/#{section.public_id}", params: update_params, headers: headers
      expect(response).to have_http_status(:success)
      expect(section.reload.name).to eq("Updated Name")
    end

    it "updates width and height" do
      update_params = { section: { width: 1200, height: 800 } }
      patch "/api/v1/restaurants/#{restaurant.public_id}/sections/#{section.public_id}", params: update_params, headers: headers
      expect(response).to have_http_status(:success)
      data = JSON.parse(response.body)['data']
      expect(data['width']).to eq(1200)
      expect(data['height']).to eq(800)
    end
  end

  describe "DELETE /api/v1/restaurants/:restaurant_id/sections/:id" do
    let!(:section) { create(:section, restaurant: restaurant) }

    it "deletes the section" do
      expect {
        delete "/api/v1/restaurants/#{restaurant.public_id}/sections/#{section.public_id}", headers: headers
      }.to change(Section, :count).by(-1)
      expect(response).to have_http_status(:success)
    end

    context "when user is staff (member)" do
      before { restaurant_user.update(role: :member) }

      it "denies deletion" do
        delete "/api/v1/restaurants/#{restaurant.public_id}/sections/#{section.public_id}", headers: headers
        expect(response).to have_http_status(:forbidden)
      end
    end
  end
end
