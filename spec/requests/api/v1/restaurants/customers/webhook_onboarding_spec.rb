# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Api::V1::Restaurants::Customers::WebhookOnboarding", type: :request do
  let(:restaurant) { create(:restaurant) }
  let(:phone) { '1234567890' }

  describe "POST /api/v1/restaurants/:restaurant_id/customers/webhooks/validate_customer" do
    context "when customer exists" do
      before do
        create(:customer, restaurant: restaurant, phone: phone)
      end

      it "returns exists true" do
        post "/api/v1/restaurants/#{restaurant.public_id}/customers/webhooks/validate_customer", params: { phone: phone }
        
        expect(response).to have_http_status(:ok)
        expect(json_response['exists']).to eq(true)
      end
    end

    context "when customer does not exist" do
      it "returns exists false" do
        post "/api/v1/restaurants/#{restaurant.public_id}/customers/webhooks/validate_customer", params: { phone: '9999999999' }
        
        expect(response).to have_http_status(:ok)
        expect(json_response['exists']).to eq(false)
      end
    end

    context "with invalid restaurant_id" do
      it "returns 404" do
        post "/api/v1/restaurants/invalid/customers/webhooks/validate_customer", params: { phone: phone }
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  def json_response
    JSON.parse(response.body)
  end
end
