# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Vouchers::Batches", type: :request do
  let(:user) { create(:user, role: :member) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }
  let!(:membership) { create(:restaurant_user, user: user, restaurant: restaurant, role: :owner) }
  let!(:batch) { create(:voucher_batch, restaurant: restaurant, scope: "selective", event_message: "Test Message") }

  it "lists voucher batches", openapi: { summary: "List Voucher Batches", "x-access-level": "public" } do
    get "/api/v2/vouchers/batches", params: { restaurant_id: restaurant.public_id }, headers: auth_headers

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).dig("data", 0, "id")).to eq(batch.public_id)
  end

  it "shows a voucher batch", openapi: { summary: "Get Voucher Batch", "x-access-level": "public" } do
    get "/api/v2/vouchers/batches/#{batch.public_id}", headers: auth_headers

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).dig("data", "id")).to eq(batch.public_id)
  end

  it "resends a voucher batch", openapi: { summary: "Resend Voucher Batch", "x-access-level": "public" } do
    post "/api/v2/vouchers/batches/#{batch.public_id}/resends", headers: auth_headers

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)["data"]).to eq("id" => batch.public_id, "resent" => true)
  end

  it "resends voucher batches in bulk", openapi: { summary: "Bulk Resend Voucher Batches", "x-access-level": "public" } do
    post "/api/v2/vouchers/batches/bulk-resends", params: { ids: [ batch.public_id ] }, headers: auth_headers

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).dig("data", 0, "id")).to eq(batch.public_id)
  end
end
