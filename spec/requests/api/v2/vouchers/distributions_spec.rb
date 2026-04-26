# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Vouchers::Distributions", type: :request do
  let(:user) { create(:user, role: :member) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }
  let!(:membership) { create(:restaurant_user, user: user, restaurant: restaurant, role: :admin) }
  let!(:voucher) { create(:voucher, restaurant: restaurant, code: "V1") }
  let!(:customer) { create(:customer, restaurant: restaurant) }

  describe "POST /api/v2/vouchers/distributions" do
    it "distributes selected vouchers to selected customers", openapi: { summary: "Distribute Vouchers", "x-access-level": "public" } do
      expect do
        post "/api/v2/vouchers/distributions",
          params: { restaurant_id: restaurant.public_id, voucher_ids: [ voucher.public_id ], customer_ids: [ customer.public_id ] },
          headers: auth_headers
      end.to change(CustomerVoucher, :count).by(1)

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["errors"]).to be_nil
    end
  end

end
