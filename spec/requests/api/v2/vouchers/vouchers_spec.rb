# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Vouchers::Vouchers", type: :request do
  let(:user) { create(:user, role: :super_admin) }
  let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, user) }
  let(:restaurant) { create(:restaurant) }
  let!(:voucher) { create(:voucher, restaurant: restaurant, code: "WELCOME10") }

  describe "GET /api/v2/vouchers" do
    it "returns vouchers with standard envelope", openapi: { summary: "List Vouchers", "x-access-level": "public" } do
      get "/api/v2/vouchers", params: { restaurant_id: restaurant.public_id }, headers: auth_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["errors"]).to be_nil
      expect(json["meta"]).to include("current_page", "total_pages")
      expect(json["data"].first).to include(
        "id" => voucher.public_id,
        "restaurant_id" => restaurant.public_id,
        "code" => "WELCOME10",
        "lifecycle_state" => "active"
      )
    end
  end

  describe "POST /api/v2/vouchers" do
    it "creates a voucher", openapi: { summary: "Create Voucher", "x-access-level": "public" } do
      post "/api/v2/vouchers",
        params: {
          restaurant_id: restaurant.public_id,
          name: "Dinner Promo",
          code: "DINNER15",
          voucher_type: "percentage",
          value: 15,
          valid_from: "2026-04-22T10:00:00+08:00",
          valid_until: "2026-05-22T10:00:00+08:00"
        },
        headers: auth_headers

      expect(response).to have_http_status(:created)
      expect(JSON.parse(response.body).dig("data", "code")).to eq("DINNER15")
    end
  end

  describe "PATCH /api/v2/vouchers/:id" do
    it "updates a voucher", openapi: { summary: "Update Voucher", "x-access-level": "public" } do
      patch "/api/v2/vouchers/#{voucher.public_id}",
        params: { is_public: true },
        headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(voucher.reload.is_public).to be(true)
    end
  end

  describe "DELETE /api/v2/vouchers/:id" do
    it "archives a voucher via lifecycle_state", openapi: { summary: "Delete Voucher", description: "Soft delete/archive only. Does not permanently remove the record.", "x-access-level": "public" } do
      delete "/api/v2/vouchers/#{voucher.public_id}", headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(voucher.reload.lifecycle_state).to eq("archived")
      expect(voucher).to be_discarded
    end
  end

  describe "PATCH /api/v2/vouchers/bulk/lifecycle" do
    it "updates voucher lifecycle in bulk", openapi: { summary: "Bulk Delete/Restore Vouchers", description: "Soft delete/archive or restore vouchers. Does not permanently remove records.", "x-access-level": "public" } do
      other_voucher = create(:voucher, restaurant: restaurant)

      patch "/api/v2/vouchers/bulk/lifecycle",
        params: { ids: [ voucher.public_id, other_voucher.public_id ], lifecycle_state: "archived" },
        headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(voucher.reload.lifecycle_state).to eq("archived")
      expect(other_voucher.reload.lifecycle_state).to eq("archived")
    end
  end

  describe "PATCH /api/v2/vouchers/bulk/visibility" do
    it "updates public visibility in bulk", openapi: { summary: "Bulk Update Voucher Visibility", "x-access-level": "public" } do
      patch "/api/v2/vouchers/bulk/visibility",
        params: { ids: [ voucher.public_id ], is_public: true },
        headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(voucher.reload.is_public).to be(true)
    end
  end

  describe "POST /api/v2/vouchers/:id/purge" do
    it "purges a voucher", openapi: { summary: "Permanently Delete Voucher", "x-access-level": "system_admin" } do
      post "/api/v2/vouchers/#{voucher.public_id}/purge", headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(Voucher.find_by(id: voucher.id)).to be_nil
    end
  end

  describe "POST /api/v2/vouchers/bulk/purge" do
    it "purges vouchers in bulk", openapi: { summary: "Bulk Permanently Delete Vouchers", "x-access-level": "system_admin" } do
      other_voucher = create(:voucher, restaurant: restaurant)

      post "/api/v2/vouchers/bulk/purge",
        params: { ids: [ other_voucher.public_id ] },
        headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(Voucher.find_by(id: other_voucher.id)).to be_nil
    end
  end
end
