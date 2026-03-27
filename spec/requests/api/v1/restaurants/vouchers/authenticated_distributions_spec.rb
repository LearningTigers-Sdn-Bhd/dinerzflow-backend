# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Api::V1::Restaurants::Vouchers::AuthenticatedDistributions", type: :request do
  let(:user) { create(:user) }
  let(:auth_header) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    { "Authorization" => "Bearer #{token}" }
  end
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
             headers: auth_header
      }.to change(CustomerVoucher, :count).by(1)

      expect(response).to have_http_status(:ok)
    end
  end

  describe "POST /distribute_all_to_all" do
    it "distributes all vouchers to all customers" do
      create(:voucher, restaurant: restaurant, code: 'V2')

      expect {
        post "/api/v1/restaurants/#{restaurant.public_id}/vouchers/distribute_all_to_all",
             headers: auth_header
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
             headers: auth_header
      }.to change(CustomerVoucher, :count).by(4)

      expect(response).to have_http_status(:ok)
      expect(json_response["success"]).to be true
    end

    it "returns 422 when voucher_ids is blank" do
      post distribute_url,
           params: { voucher_ids: [], customer_ids: [ customer.public_id ] },
           headers: auth_header

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_response["success"]).to be false
    end

    it "returns 422 when customer_ids is blank" do
      post distribute_url,
           params: { voucher_ids: [ voucher.public_id ], customer_ids: [] },
           headers: auth_header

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
           headers: auth_header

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
           headers: auth_header

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_response["success"]).to be false
    end

    it "is idempotent — distributing the same pair twice does not error or duplicate records" do
      distribute_params = {
        voucher_ids: [ voucher.public_id ],
        customer_ids: [ customer.public_id ]
      }

      post distribute_url, params: distribute_params, headers: auth_header
      expect(response).to have_http_status(:ok)
      first_count = CustomerVoucher.count

      post distribute_url, params: distribute_params, headers: auth_header
      expect(response).to have_http_status(:ok)
      expect(CustomerVoucher.count).to eq(first_count)
    end
  end

  describe "GET /customer_vouchers" do
    it "returns a specific customer's vouchers" do
      create(:customer_voucher, customer: customer, voucher: voucher)

      get "/api/v1/restaurants/#{restaurant.public_id}/vouchers/customer_vouchers",
          params: { public_id: customer.public_id },
          headers: auth_header

      expect(response).to have_http_status(:ok)
      expect(json_response['public_ids'].length).to eq(1)
    end
  end

  def json_response
    JSON.parse(response.body)
  end
end
