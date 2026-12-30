# frozen_string_literal: true

require "rails_helper"
require "support/pos_helpers"

RSpec.describe "Api::V2::Pos::Members", type: :request do
  include_context "with a POS restaurant"

  def points(member) = data(:get, "members", { phone: member }, as_user: cashier)["points"]

  it "signs up a member once, however the phone number is typed" do
    expect(data(:get, "members", { phone: "012-345 6789" }, as_user: cashier)).to be_nil
    member = data(:post, "members", { phone: "012-345 6789", name: "Aisyah" }, as_user: cashier)
    expect(restaurant.customers.sole.phone).to eq("+60123456789")

    expect(data(:post, "members", { phone: "+60 12 345 6789", name: "Other" })["id"]).to eq(member["id"])
    expect(data(:get, "members", { phone: "60123456789" })["name"]).to eq("Aisyah")
    expect(error(:get, "members", { phone: "012" })).to include("full phone number")
    create(:customer, restaurant: create(:restaurant), phone: "+60199999999")
    expect(data(:get, "members", { phone: "0199999999" })).to be_nil
  end

  it "earns points on a plain sale and takes them back with a refund" do
    open_shift
    member = data(:post, "members", { phone: "0123456789", name: "Aisyah" })
    before = points("0123456789")
    order = order_with(quantity: 3)
    data(:put, "orders/#{order["id"]}/member", { member_id: member["id"] }, as_user: cashier)
    paid = pay(order["id"], order["total"])["data"]

    expect(paid).to include("points_earned" => 30, "customer" => include("name" => "Aisyah"))
    expect(points("0123456789")).to eq(before + 30)

    refund(paid, (paid["total"].to_d / 2).to_s)
    expect(points("0123456789")).to eq(before + 15)
    refund(paid, (paid["total"].to_d / 2).to_s)
    expect(points("0123456789")).to eq(before)
  end

  it "refuses a member of another restaurant" do
    stranger = create(:customer, restaurant: create(:restaurant))
    call(:put, "orders/#{order_with["id"]}/member", { member_id: stranger.public_id })
    expect(response).to have_http_status(:not_found)
  end

  describe "merging bills" do
    it "moves the items and closes the other bill" do
      first = order_with(quantity: 2)
      second = order_with(quantity: 1, guests: 3)
      merged = data(:post, "orders/#{first["id"]}/merge", { order_id: second["id"] }, as_user: cashier)

      expect(merged).to include("subtotal" => "30.0", "guests" => 4)
      expect(data(:get, "orders/#{second["id"]}")).to include("status" => "voided", "total" => "0.0", "lines" => [])
      expect(error(:post, "orders/#{first["id"]}/merge", { order_id: second["id"] })).to include("already voided")
      expect(error(:post, "orders/#{first["id"]}/merge", { order_id: first["id"] })).to include("another bill")
    end

    it "keeps money where it was paid" do
      open_shift
      first = order_with
      second = order_with
      pay(second["id"], "5")
      expect(error(:post, "orders/#{first["id"]}/merge", { order_id: second["id"] })).to include("has payments")
      expect(data(:get, "orders/#{second["id"]}")["lines"].size).to eq(1)
    end
  end

  it "restarts the short number each business day" do
    travel_to(Time.utc(2027, 1, 5, 4)) { expect([ order_with, order_with ].pluck("daily_number")).to eq([ 1, 2 ]) }
    travel_to(Time.utc(2027, 1, 6, 4)) { expect(order_with).to include("daily_number" => 1, "number" => 3) }
  end
end
