# frozen_string_literal: true

require "rails_helper"
require "support/pos_helpers"

RSpec.describe "Api::V2::Public::Pos::Tables", type: :request do
  include_context "with a POS restaurant"

  let(:config) { { tax_rate: 6, qr_ordering: true } }

  def guest(verb, path = "", params = {}, token: table.qr_token)
    public_send(verb, "/api/v2/public/pos/tables/#{token}#{path}", params: verb == :get ? params : params.to_json,
      headers: { "Accept" => "application/json", "Content-Type" => "application/json" })
    JSON.parse(response.body)
  end

  def send_order(batch: "b1", quantity: 1, item_id: item.id)
    guest(:post, "/orders", { batch: batch, lines: [ { item_id: item_id, quantity: quantity, note: "No egg" } ] })
  end

  it "shows the menu without recipes or sold out dishes", openapi: { summary: "Show Table Menu", "x-access-level": "public" } do
    item
    create(:pos_item, restaurant: restaurant, name: "Gone", is_available: false)

    body = guest(:get)["data"]
    expect(body).to include("restaurant_name" => restaurant.name, "accepting" => false, "orders" => [])
    names = body["categories"].flat_map { |category| category["items"] }
    expect(names.sole).to include("name" => "Nasi Lemak")
    expect(names.sole).not_to have_key("recipe")
  end

  it "waits for staff, adds to the same bill, and ignores a repeated send", openapi: { summary: "Order From Table", "x-access-level": "public" } do
    open_shift
    send_order
    expect(response).to have_http_status(:created)
    send_order
    send_order(batch: "b2")

    order = PosOrder.sole
    expect(order).to have_attributes(table: table, opened_by: nil, total: BigDecimal("21.2"))
    expect(order.pos_order_lines).to all(be_draft & have_attributes(from_guest: true, note: "No egg"))

    data(:post, "orders/#{order.public_id}/fire", as_user: cashier)
    expect(guest(:get)["data"]["orders"][0]["lines"].map { |line| line["status"] }.uniq).to eq([ "sent" ])
  end

  it "sends straight to the kitchen when the restaurant wants that, but not what staff are still typing" do
    feature.update!(config: config.merge(qr_auto_accept: true))
    open_shift
    order_with
    send_order

    expect(PosOrder.sole.pos_order_lines.map { |line| [ line.from_guest, line.status ] }).to contain_exactly([ false, "draft" ], [ true, "sent" ])
  end

  it "caps portions per dish and per bill, also when orders go straight to the kitchen" do
    feature.update!(config: config.merge(qr_auto_accept: true))
    open_shift
    split = [ "a", "b" ].map { |note| { item_id: item.id, quantity: 15, note: note } }
    expect(guest(:post, "/orders", { batch: "s", lines: split }).dig("errors", 0, "message")).to include("between 1 and 20")

    5.times { |n| send_order(batch: "full#{n}", quantity: 20) }
    expect(response).to have_http_status(:created)
    expect(send_order(batch: "over").dig("errors", 0, "message")).to include("ask our staff")
    expect(PosOrderLine.sum(:quantity)).to eq(100)
  end

  it "refuses when closed, switched off, replaced, or asked for silly amounts" do
    expect(send_order.dig("errors", 0, "message")).to include("not taking orders")
    open_shift
    expect(send_order(quantity: 500).dig("errors", 0, "message")).to include("between 1 and 20")
    send_order(item_id: create(:pos_item).id)
    expect(response).to have_http_status(:not_found)
    expect(PosOrder.count).to eq(0)

    old = table.qr_token
    data(:patch, "table-qr-codes/#{table.id}")
    guest(:get, token: old)
    expect(response).to have_http_status(:not_found)
    guest(:get, token: "nonsense")
    expect(response).to have_http_status(:not_found)

    feature.update!(config: {})
    guest(:get, token: table.reload.qr_token)
    expect(response).to have_http_status(:not_found)
  end
end
