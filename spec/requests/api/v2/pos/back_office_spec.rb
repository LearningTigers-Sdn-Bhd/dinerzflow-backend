# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Pos::BackOffice", type: :request do
  let(:restaurant) { create(:restaurant) }
  let!(:feature) { create(:restaurant_feature, restaurant: restaurant, feature: :native_pos) }
  let(:manager) { create(:user).tap { |user| create(:restaurant_user, restaurant: restaurant, user: user, role: :owner) } }
  let(:cashier) { create(:user).tap { |user| create(:restaurant_user, restaurant: restaurant, user: user, role: :member) } }

  def call(verb, path, params = {}, as_user: manager)
    headers = Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json", "Content-Type" => "application/json" }, as_user)
    params = { restaurant_id: restaurant.public_id, **params }
    public_send(verb, "/api/v2/pos/#{path}", params: verb == :get ? params : params.to_json, headers: headers)
    JSON.parse(response.body)
  end

  it "lets managers build the menu and staff read it", openapi: { summary: "List POS Menu" } do
    category = call(:post, "categories", { name: "Mains" })["data"]
    groups = [ { name: "Spice", min: 0, max: 1, options: [ { name: "Hot", price: 0 } ] } ]
    call(:post, "items", { name: "Laksa", price: "14.50", pos_category_id: category["id"], modifier_groups: groups })
    expect(response).to have_http_status(:created)

    menu = call(:get, "categories", as_user: cashier)["data"]
    expect(menu.sole["items"].sole).to include("name" => "Laksa", "price" => "14.5")

    call(:post, "categories", { name: "Nope" }, as_user: cashier)
    expect(response).to have_http_status(:forbidden)
    call(:delete, "categories/#{category["id"]}")
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "rejects a modifier group nobody could satisfy" do
    category = create(:pos_category, restaurant: restaurant)
    groups = [ { name: "Size", min: 2, max: 2, options: [ { name: "Only", price: 0 } ] } ]

    call(:post, "items", { name: "Tea", price: 3, pos_category_id: category.id, modifier_groups: groups })
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "counts the drawer blind and reports the variance to managers", openapi: { summary: "Close POS Shift" } do
    shift = call(:post, "shifts", { opening_cash: 100 }, as_user: cashier)["data"]
    expect(shift).not_to have_key("expected_cash")
    expect(call(:post, "shifts", { opening_cash: 1 })["errors"][0]["message"]).to eq("A shift is already open on this till")

    call(:post, "shifts/#{shift["id"]}/movements", { kind: "paid_out", amount: 30, reason: "Ice" }, as_user: cashier)
    call(:post, "shifts/#{shift["id"]}/close", { counted_cash: 65 }, as_user: cashier)

    expect(call(:get, "shifts")["data"].sole).to include("expected_cash" => "70.0", "variance" => "-5.0")
    expect(call(:get, "shifts/current")["data"]).to be_nil
    expect(call(:post, "shifts/#{shift["id"]}/close", { counted_cash: 65 })["errors"]).to be_present
  end

  it "reports settled sales for the restaurant's day", openapi: { summary: "POS Sales Report" } do
    item = create(:pos_item, restaurant: restaurant, name: "Satay", price: 20)
    shift = create_shift
    order = Pos::OrderService.create(restaurant: restaurant, user: manager, order_type: "takeaway")
    service = Pos::OrderService.new(order, user: manager, manager: true)
    service.add_line(item: item, quantity: 2)
    service.pay(payment_method: "card", amount: 40, idempotency_key: "a")
    service.refund(payment_id: order.pos_payments.first.id, amount: 5, reason: "Late", idempotency_key: "b")

    report = call(:get, "reports/sales")["data"]
    expect(report).to include("orders_count" => 1, "total" => "40.0", "refunds" => "5.0")
    expect(report["payment_methods"]).to include(include("payment_method" => "card", "net" => "35.0"))
    expect(report["items"]).to match([ include("name" => "Satay", "quantity" => 2, "sales" => "40.0") ])
    expect(call(:get, "reports/sales", { from: "2020-01-01" })["data"]).to include("orders_count" => 0)
    expect(shift).to be_open

    call(:get, "reports/sales", as_user: cashier)
    expect(response).to have_http_status(:forbidden)
  end

  it "maps POS permissions by role" do
    permissions = ->(user) { Users::PermissionMapService.new(user).call[:restaurants][restaurant.public_id][:permissions] }

    expect(permissions.(manager)).to include("feature:native_pos", "pos:operate", "pos:manage")
    expect(permissions.(cashier)).to include("pos:operate")
    expect(permissions.(cashier)).not_to include("pos:manage")
  end

  it "rejects tax rates outside 0 to 100" do
    expect(RestaurantFeature.new(restaurant: restaurant, feature: :native_pos, config: { tax_rate: 600 })).not_to be_valid
  end

  def create_shift = restaurant.pos_shifts.create!(pos_register: restaurant.pos_registers.create!(name: "Till 1"), opened_by: manager, opening_cash: 0)
end
