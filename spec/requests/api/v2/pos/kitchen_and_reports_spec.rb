# frozen_string_literal: true

require "rails_helper"
require "support/pos_helpers"

RSpec.describe "Api::V2::Pos kitchen stations, courses and reports", type: :request do
  include_context "with a POS restaurant"

  it "tells each station what to make, and brings back a dish served by mistake" do
    item.pos_category.update!(station: "  Hot   kitchen ")
    order = order_with
    data(:post, "orders/#{order["id"]}/fire")
    line = data(:get, "kitchen-lines").sole
    expect(line).to include("station" => "Hot kitchen")

    call(:patch, "kitchen-lines/#{line["id"]}", { status: "served" })
    expect(data(:get, "kitchen-lines")).to be_empty
    expect(data(:get, "kitchen-lines/served", as_user: cashier).sole["id"]).to eq(line["id"])

    call(:patch, "kitchen-lines/#{line["id"]}", { status: "ready" })
    expect(data(:get, "kitchen-lines").sole["status"]).to eq("ready")
    expect(data(:get, "kitchen-lines/served")).to be_empty
  end

  it "sends one course and keeps the rest until payment" do
    open_shift
    order = order_with
    dessert = create(:pos_item, restaurant: restaurant, price: 5)
    order = data(:post, "orders/#{order["id"]}/lines", { item_id: dessert.id })
    first, second = order["lines"].pluck("id")

    fired = data(:post, "orders/#{order["id"]}/fire", { line_ids: [ first ] })
    expect(fired["lines"].pluck("status")).to eq(%w[sent draft])
    expect(error(:post, "orders/#{order["id"]}/fire", { line_ids: [ first ] })).to include("no new items")
    expect(pay(order["id"], fired["total"])["data"]["lines"].find { |line| line["id"] == second }["status"]).to eq("sent")
  end

  it "reports sales by dish, day, hour and staff in local time" do
    restaurant.update!(timezone: "Asia/Kuala_Lumpur")
    # 23:30 on the 4th in UTC is 07:30 on the 5th in Kuala Lumpur.
    travel_to(Time.utc(2027, 1, 4, 23, 30)) do
      open_shift
      paid_order(quantity: 2)
    end
    travel_to(Time.utc(2027, 1, 5, 4)) do
      report = data(:get, "reports/sales", { from: "2027-01-05", to: "2027-01-05" })
      expect(report["items"].sole).to include("name" => "Nasi Lemak", "quantity" => 2, "sales" => "20.0")
      expect(report["days"].sole).to include("period" => "2027-01-05", "orders_count" => 1, "total" => "23.2")
      expect(report["hours"].sole).to include("period" => "07")
      expect(report["staff"].sole).to include("name" => manager.name, "orders_count" => 1, "total" => "23.2")
    end
  end
end
