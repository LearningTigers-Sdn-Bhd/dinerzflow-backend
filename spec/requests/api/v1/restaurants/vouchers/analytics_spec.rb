# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Api::V1::Restaurants::Vouchers::Analytics", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:jwt_token) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    token
  end
  let(:api_key) { create(:api_key, user: user) }
  let(:restaurant) { create(:restaurant) }
  let(:restaurant_id) { restaurant.public_id }
  let!(:vouchers) { create_list(:voucher, 3, restaurant: restaurant) }
  let(:customer) { create(:customer, restaurant: restaurant) }

  before do
    # Distribute some vouchers
    vouchers.each do |v|
      cv = create(:customer_voucher, customer: customer, voucher: v)
      create(:customer_voucher_redemption, customer_voucher: cv, redeemed_at: Time.current)
    end
  end

  describe "GET /analytics" do
    let(:path) { "/api/v1/restaurants/#{restaurant_id}/vouchers/analytics" }

    it "returns voucher analytics" do
      get path, headers: { "Authorization" => "Bearer #{jwt_token}" }

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['success']).to be true
      expect(json['data']).to have_key('summary')
      expect(json['data']).to have_key('top_vouchers')
      expect(json['data']).to have_key('recent_activity')
      expect(json['data']).to have_key('redemption_trends')

      expect(json['data']['summary']['total_vouchers']).to eq(3)
      expect(json['data']['summary']['total_distributed']).to eq(3)
      expect(json['data']['summary']['total_redeemed']).to eq(3)
    end

    it "returns voucher analytics with API key auth" do
      get path, headers: { "Authorization" => "Bearer #{api_key.raw_token}" }

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['success']).to be true
      expect(json['data']['summary']['total_vouchers']).to eq(3)
    end

    it "requires authentication" do
      get path
      expect(response).to have_http_status(:unauthorized)
    end
  end
end
