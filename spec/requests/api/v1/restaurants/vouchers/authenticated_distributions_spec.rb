# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Api::V1::Restaurants::Vouchers::AuthenticatedDistributions", type: :request do
  let(:user) { create(:user) }
  let(:jwt_headers) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    { "Authorization" => "Bearer #{token}" }
  end
  let(:api_key) { create(:api_key, user: user) }
  let(:api_key_headers) { { "Authorization" => "Bearer #{api_key.raw_token}" } }
  let(:restaurant) { create(:restaurant) }
  let!(:voucher) { create(:voucher, restaurant: restaurant, code: 'V1') }
  let!(:customer) { create(:customer, restaurant: restaurant) }

  before do
    create(:restaurant_user, user: user, restaurant: restaurant, role: 'admin')
  end

  describe "POST /vouchers/:id/distribute_to_all" do
    it "distributes a specific voucher to all customers" do
      expect {
        post "/api/v1/restaurants/#{restaurant.public_id}/vouchers/#{voucher.public_id}/distribute_to_all",
             headers: jwt_headers
      }.to change(CustomerVoucher, :count).by(1)

      expect(response).to have_http_status(:ok)
    end
  end

  describe "POST /distribute_all_to_all" do
    it "distributes all vouchers to all customers" do
      create(:voucher, restaurant: restaurant, code: 'V2')

      expect {
        post "/api/v1/restaurants/#{restaurant.public_id}/vouchers/distribute_all_to_all",
             headers: jwt_headers
      }.to change(CustomerVoucher, :count).by(2)

      expect(response).to have_http_status(:ok)
    end
  end

  describe "POST /distribute" do
    let!(:voucher2) { create(:voucher, restaurant: restaurant, code: "V2") }
    let!(:customer2) { create(:customer, restaurant: restaurant) }

    def distribute_url
      "/api/v1/restaurants/#{restaurant.public_id}/vouchers/distribute"
    end

    it "distributes selected vouchers to selected customers" do
      expect {
        post distribute_url,
             params: {
               voucher_ids: [ voucher.public_id, voucher2.public_id ],
               customer_ids: [ customer.public_id, customer2.public_id ]
             },
             headers: jwt_headers
      }.to change(CustomerVoucher, :count).by(4)

      expect(response).to have_http_status(:ok)
      expect(json_response["success"]).to be true
    end

    it "returns 422 when voucher_ids is blank" do
      post distribute_url,
           params: { voucher_ids: [], customer_ids: [ customer.public_id ] },
           headers: jwt_headers

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_response["success"]).to be false
    end

    it "returns 422 when customer_ids is blank" do
      post distribute_url,
           params: { voucher_ids: [ voucher.public_id ], customer_ids: [] },
           headers: jwt_headers

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_response["success"]).to be false
    end

    it "returns 403 when user is a member" do
      member = create(:user)
      create(:restaurant_user, user: member, restaurant: restaurant, role: "member")
      member_token, _payload = Warden::JWTAuth::UserEncoder.new.call(member, :user, nil)
      member_header = { "Authorization" => "Bearer #{member_token}" }

      post distribute_url,
           params: {
             voucher_ids: [ voucher.public_id ],
             customer_ids: [ customer.public_id ]
           },
           headers: member_header

      expect(response).to have_http_status(:forbidden)
    end

    it "returns failure when voucher public_ids don't belong to the restaurant" do
      other_voucher = create(:voucher)

      post distribute_url,
           params: {
             voucher_ids: [ other_voucher.public_id ],
             customer_ids: [ customer.public_id ]
           },
           headers: jwt_headers

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_response["success"]).to be false
    end

    it "returns failure when customer public_ids don't belong to the restaurant" do
      other_customer = create(:customer)

      post distribute_url,
           params: {
             voucher_ids: [ voucher.public_id ],
             customer_ids: [ other_customer.public_id ]
           },
           headers: jwt_headers

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_response["success"]).to be false
    end

    it "is idempotent — distributing the same pair twice does not error or duplicate records" do
      distribute_params = {
        voucher_ids: [ voucher.public_id ],
        customer_ids: [ customer.public_id ]
      }

      post distribute_url, params: distribute_params, headers: jwt_headers
      expect(response).to have_http_status(:ok)
      first_count = CustomerVoucher.count

      post distribute_url, params: distribute_params, headers: jwt_headers
      expect(response).to have_http_status(:ok)
      expect(CustomerVoucher.count).to eq(first_count)
    end

    it "distributes selected vouchers to selected customers using API key auth" do
      expect {
        post distribute_url,
             params: {
               voucher_ids: [ voucher.public_id, voucher2.public_id ],
               customer_ids: [ customer.public_id, customer2.public_id ]
             },
             headers: api_key_headers
      }.to change(CustomerVoucher, :count).by(4)

      expect(response).to have_http_status(:ok)
      expect(json_response["success"]).to be true
    end
  end

  describe "GET /customer_vouchers" do
    it "returns a specific customer's vouchers" do
      create(:customer_voucher, customer: customer, voucher: voucher)

      get "/api/v1/restaurants/#{restaurant.public_id}/vouchers/customer_vouchers",
          params: { public_id: customer.public_id },
          headers: jwt_headers

      expect(response).to have_http_status(:ok)
      expect(json_response['vouchers'].length).to eq(1)
    end
  end

  describe "GET /ownership" do
    let!(:voucher2) { create(:voucher, restaurant: restaurant, code: "V2") }
    let!(:customer2) { create(:customer, restaurant: restaurant) }

    def ownership_url
      "/api/v1/restaurants/#{restaurant.public_id}/vouchers/ownership"
    end

    it "returns ownership map for customers who own at least one of the requested vouchers" do
      create(:customer_voucher, customer: customer, voucher: voucher)

      get ownership_url,
          params: { voucher_ids: [ voucher.public_id ] },
          headers: jwt_headers

      expect(response).to have_http_status(:ok)
      ownership = json_response.dig("data", "ownership")
      expect(ownership[customer.public_id]).to contain_exactly(voucher.code)
      expect(ownership[customer2.public_id]).to be_nil
    end

    it "returns multiple codes per customer when they own several of the requested vouchers" do
      create(:customer_voucher, customer: customer, voucher: voucher)
      create(:customer_voucher, customer: customer, voucher: voucher2)

      get ownership_url,
          params: { "voucher_ids[]": voucher.public_id, "voucher_ids[1]": voucher2.public_id },
          headers: jwt_headers

      get ownership_url,
          params: { voucher_ids: [ voucher.public_id, voucher2.public_id ] },
          headers: jwt_headers

      ownership = json_response.dig("data", "ownership")
      expect(ownership[customer.public_id]).to contain_exactly(voucher.code, voucher2.code)
    end

    it "returns an empty ownership hash when no customers own any of the requested vouchers" do
      get ownership_url,
          params: { voucher_ids: [ voucher.public_id, voucher2.public_id ] },
          headers: jwt_headers

      expect(response).to have_http_status(:ok)
      expect(json_response.dig("data", "ownership")).to eq({})
    end

    it "ignores voucher_ids that do not belong to the restaurant" do
      other_voucher = create(:voucher)
      create(:customer_voucher, customer: customer, voucher: other_voucher)

      get ownership_url,
          params: { voucher_ids: [ other_voucher.public_id ] },
          headers: jwt_headers

      expect(response).to have_http_status(:ok)
      expect(json_response.dig("data", "ownership")).to eq({})
    end

    it "returns 200 when user is a member (read-only endpoint)" do
      member = create(:user)
      create(:restaurant_user, user: member, restaurant: restaurant, role: "member")
      member_token, _payload = Warden::JWTAuth::UserEncoder.new.call(member, :user, nil)
      member_header = { "Authorization" => "Bearer #{member_token}" }

      get ownership_url,
          params: { voucher_ids: [ voucher.public_id ] },
          headers: member_header

      expect(response).to have_http_status(:ok)
    end

    it "returns ownership when authenticated with API key" do
      create(:customer_voucher, customer: customer, voucher: voucher)

      get ownership_url,
          params: { voucher_ids: [ voucher.public_id ] },
          headers: api_key_headers

      expect(response).to have_http_status(:ok)
      expect(json_response.dig("data", "ownership", customer.public_id)).to contain_exactly(voucher.code)
    end
  end

  def json_response
    JSON.parse(response.body)
  end
end
