# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Webhooks Authentication", type: :request do
  let(:user) { create(:user) }
  let(:api_key) { create(:api_key, user: user) }
  let(:jwt_token) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    token
  end
  let(:restaurant) { create(:restaurant) }
  let!(:restaurant_user) { create(:restaurant_user, restaurant: restaurant, user: user, role: :owner) }

  let(:other_restaurant) { create(:restaurant) }

  describe "Authentication" do
    it "allows access with a valid bearer token" do
      # Using book_init as a test endpoint
      post "/api/v1/webhooks/reservations/book_init",
           params: { restaurant_public_id: restaurant.public_id, phone: "123456" },
           headers: { "Authorization" => "Bearer #{api_key.raw_token}" }

      expect(response).to have_http_status(:ok)
    end

    it "returns 401 with an invalid token" do
      post "/api/v1/webhooks/reservations/book_init",
           params: { restaurant_public_id: restaurant.public_id, phone: "123456" },
           headers: { "Authorization" => "Bearer invalid_token" }

      expect(response).to have_http_status(:unauthorized)
      expect(JSON.parse(response.body)["error"]).to eq("Invalid or expired API key")
    end

    it "returns 401 with an expired token" do
      api_key.update_columns(expired_at: 1.day.ago)

      post "/api/v1/webhooks/reservations/book_init",
           params: { restaurant_public_id: restaurant.public_id, phone: "123456" },
           headers: { "Authorization" => "Bearer #{api_key.raw_token}" }

      expect(response).to have_http_status(:unauthorized)
    end

    it "rejects JWT tokens because webhooks are API-key-only" do
      post "/api/v1/webhooks/reservations/book_init",
           params: { restaurant_public_id: restaurant.public_id, phone: "123456" },
           headers: { "Authorization" => "Bearer #{jwt_token}" }

      expect(response).to have_http_status(:unauthorized)
      expect(JSON.parse(response.body)["error"]).to eq("Invalid or expired API key")
    end
  end

  describe "Authorization" do
    it "allows access to a restaurant the user owns" do
      post "/api/v1/webhooks/reservations/book_init",
           params: { restaurant_public_id: restaurant.public_id, phone: "123456" },
           headers: { "Authorization" => "Bearer #{api_key.raw_token}" }

      expect(response).to have_http_status(:ok)
    end

    it "denies access to a restaurant the user does not own" do
      post "/api/v1/webhooks/reservations/book_init",
           params: { restaurant_public_id: other_restaurant.public_id, phone: "123456" },
           headers: { "Authorization" => "Bearer #{api_key.raw_token}" }

      expect(response).to have_http_status(:forbidden)
      expect(JSON.parse(response.body)["message"]).to eq("You do not have access to this restaurant")
    end
  end
end
