# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Users::Permissions", type: :request do
  let(:permission_url) { "/api/v2/me/permission" }

  describe "GET /api/v2/me/permission" do
    it "returns system permissions for a super admin", openapi: { summary: "Get User Permissions", "x-access-level": "public" } do
      user = create(:user, role: :super_admin)
      auth_headers = Devise::JWT::TestHelpers.auth_headers({}, user)
      restaurant = create(:restaurant)

      get permission_url, headers: auth_headers

      expect(response).to have_http_status(:ok)

      json = JSON.parse(response.body)
      data = json.fetch("data")
      restaurant_permissions = data.fetch("restaurants").fetch(restaurant.public_id)

      expect(data.dig("system", "permissions")).to include("restaurants:create")
      expect(restaurant_permissions.fetch("role")).to eq("owner")
      expect(restaurant_permissions.fetch("assignable_roles")).to match_array(%w[owner admin member])
      expect(restaurant_permissions.fetch("manageable_roles")).to match_array(%w[owner admin member])
      expect(restaurant_permissions.fetch("permissions")).to include(
        "restaurant:update",
        "restaurant:archive",
        "restaurant:purge",
        "members:create",
        "members:update",
        "members:remove"
      )
    end

    it "returns owner-scoped permissions for a restaurant owner" do
      user = create(:user, role: :member)
      auth_headers = Devise::JWT::TestHelpers.auth_headers({}, user)
      restaurant = create(:restaurant)
      create(:restaurant_user, restaurant: restaurant, user: user, role: :owner)
      create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation, is_enabled: true)

      get permission_url, headers: auth_headers

      expect(response).to have_http_status(:ok)

      json = JSON.parse(response.body)
      restaurant_permissions = json.fetch("data").fetch("restaurants").fetch(restaurant.public_id)

      expect(json.dig("data", "system", "permissions")).to eq([])
      expect(restaurant_permissions.fetch("role")).to eq("owner")
      expect(restaurant_permissions.fetch("assignable_roles")).to match_array(%w[owner admin member])
      expect(restaurant_permissions.fetch("manageable_roles")).to match_array(%w[admin member])
      
      permissions = restaurant_permissions.fetch("permissions")
      expect(permissions).to include(
        "feature:table_reservation",
        "restaurant:view",
        "restaurant:update",
        "members:create",
        "members:update",
        "members:remove",
        "vouchers:archive",
        "customers:archive",
        "customers:purge",
        "sections:delete",
        "webhook_integrations:view"
      )
      expect(permissions).not_to include(
        "restaurant:archive",
        "restaurant:purge",
        "feature:pos_system_integration",
        "feature:surprise_mechanics"
      )
      
      # Ensure features key is GONE
      expect(restaurant_permissions).not_to have_key("features")
    end

    it "returns admin-scoped permissions for a restaurant admin (feature disabled)" do
      user = create(:user, role: :member)
      auth_headers = Devise::JWT::TestHelpers.auth_headers({}, user)
      restaurant = create(:restaurant)
      create(:restaurant_user, restaurant: restaurant, user: user, role: :admin)

      get permission_url, headers: auth_headers

      expect(response).to have_http_status(:ok)

      json = JSON.parse(response.body)
      restaurant_permissions = json.fetch("data").fetch("restaurants").fetch(restaurant.public_id)

      expect(restaurant_permissions.fetch("role")).to eq("admin")
      
      permissions = restaurant_permissions.fetch("permissions")
      expect(permissions).to include(
        "members:create",
        "members:update",
        "members:remove",
        "vouchers:create",
        "vouchers:update",
        "customers:archive"
      )
      # Functional permissions should be MISSING because feature is disabled
      expect(permissions).not_to include(
        "feature:table_reservation",
        "sections:create",
        "tables:update",
        "reservations:cancel",
        "restaurant:update",
        "customers:purge",
        "sections:delete",
        "webhook_integrations:view"
      )
    end

    it "returns member-scoped permissions for a restaurant member (feature disabled)" do
      user = create(:user, role: :member)
      auth_headers = Devise::JWT::TestHelpers.auth_headers({}, user)
      restaurant = create(:restaurant)
      create(:restaurant_user, restaurant: restaurant, user: user, role: :member)

      get permission_url, headers: auth_headers

      expect(response).to have_http_status(:ok)

      json = JSON.parse(response.body)
      restaurant_permissions = json.fetch("data").fetch("restaurants").fetch(restaurant.public_id)

      expect(restaurant_permissions.fetch("role")).to eq("member")
      
      permissions = restaurant_permissions.fetch("permissions")
      expect(permissions).to include(
        "restaurant:view",
        "vouchers:view",
        "vouchers:redeem",
        "customers:view",
        "customers:create",
        "customers:update",
        "recommendations:view"
      )
      # Functional permissions should be MISSING because feature is disabled
      expect(permissions).not_to include(
        "feature:table_reservation",
        "sections:view",
        "tables:view",
        "reservations:view",
        "reservations:create",
        "reservations:update",
        "members:create",
        "vouchers:create",
        "customers:archive",
        "reservations:cancel",
        "webhook_integrations:view"
      )
    end

    it "returns no restaurant entries for a user without memberships" do
      user = create(:user, role: :member)
      auth_headers = Devise::JWT::TestHelpers.auth_headers({}, user)
      create(:restaurant)

      get permission_url, headers: auth_headers

      expect(response).to have_http_status(:ok)

      json = JSON.parse(response.body)
      expect(json.dig("data", "system", "permissions")).to eq([])
      expect(json.dig("data", "restaurants")).to eq({})
    end
  end
end
