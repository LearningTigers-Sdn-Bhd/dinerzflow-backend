# frozen_string_literal: true

require "swagger_helper"

RSpec.describe "Api::V1::Restaurants::Overview", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:Authorization) do
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    "Bearer #{token}"
  end

  path "/api/v1/restaurants/{id}" do
    parameter name: :id, in: :path, type: :string, description: "public_id or slug"

    get "Retrieves a restaurant with overview data" do
      tags "Restaurants"
      produces "application/json"
      security [ Bearer: [] ]

      response "200", "restaurant found with overview" do
        let(:record) { create(:restaurant) }
        let(:id) { record.public_id }

        before do
          create(:customer, restaurant: record)
          create(:voucher, restaurant: record, active_status: true)
        end

        run_test! do |response|
          json = JSON.parse(response.body)
          expect(json["success"]).to be true
          expect(json["data"]).to have_key("overview")
          expect(json["data"]["overview"]).to have_key("metrics")
          expect(json["data"]["overview"]).to have_key("recent_activity")
          
          metrics = json["data"]["overview"]["metrics"]
          expect(metrics["active_vouchers"]).to eq(1)
          expect(metrics["new_customers"]).to eq(1)
        end
      end
    end
  end
end
