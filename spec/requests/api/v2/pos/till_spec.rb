# frozen_string_literal: true

require "rails_helper"
require "support/pos_helpers"

RSpec.describe "Api::V2::Pos::Tills", type: :request do
  include_context "with a POS restaurant"

  it "runs one shift per till and sends money to the chosen drawer", openapi: { summary: "List POS Tills" } do
    first = data(:get, "registers", as_user: cashier).sole
    bar = data(:post, "registers", { name: "Bar" })
    open_shift(register_id: first["id"])
    open_shift(register_id: bar["id"])
    order = order_with

    expect(pay(order["id"], order["total"], method: "cash").dig("errors", 0, "message")).to include("Choose which till")
    pay(order["id"], order["total"], method: "cash", register_id: bar["id"])

    expect(data(:get, "shifts/current", { register_id: bar["id"] })["expected_cash"]).to eq("111.6")
    expect(data(:get, "shifts/current", { register_id: first["id"] })["expected_cash"]).to eq("100.0")
    expect(error(:delete, "registers/#{bar["id"]}")).to include("has shifts")
  end

  it "keeps the tip on top of the bill, in the drawer and in the report" do
    open_shift
    order = order_with
    paid = pay(order["id"], order["total"], method: "cash", tip: "2.00", tendered: "20")["data"]

    # 11.60 + 2.00 = 13.60, so 6.40 goes back.
    expect(paid).to include("status" => "paid", "tip_amount" => "2.0")
    expect(paid["payments"][0]["change"]).to eq("6.4")
    expect(data(:get, "shifts/current")["expected_cash"]).to eq("113.6")
    expect(data(:get, "reports/sales")).to include("tips" => "2.0", "total" => "11.6")

    refund(paid, paid["total"])
    expect(data(:get, "shifts/current")["expected_cash"]).to eq("102.0")
  end

  describe "vouchers" do
    let(:customer) { create(:customer, restaurant: restaurant) }

    def voucher_for(*traits)
      create(:customer_voucher, customer: customer, voucher: create(:voucher, *traits, restaurant: restaurant, valid_from: 1.day.ago))
    end

    it "gives one portion of the chosen dish free, and notices when that dish is gone" do
      open_shift
      free = voucher_for(:free_items)
      order = order_with(quantity: 2)
      path = "orders/#{order["id"]}/discount"

      expect(error(:put, path, { voucher_code: free.code })).to include("Choose the dish")
      discounted = data(:put, path, { voucher_code: free.code, line_id: order["lines"][0]["id"] })
      expect(discounted).to include("discount_type" => "free_item", "discount_amount" => "10.0", "subtotal" => "20.0")

      call(:delete, "orders/#{order["id"]}/lines/#{order["lines"][0]["id"]}")
      other = create(:pos_item, restaurant: restaurant, price: 5)
      order = data(:post, "orders/#{order["id"]}/lines", { item_id: other.id })
      expect(order["discount_amount"]).to eq("0.0")
      expect(pay(order["id"], order["total"]).dig("errors", 0, "message")).to include("no longer on the bill")
      expect(PosPayment.count).to eq(0)
    end

    it "takes points back with a part refund, and returns the voucher with a full one" do
      open_shift
      voucher = voucher_for(:fixed)
      order = order_with(quantity: 3)
      order = data(:put, "orders/#{order["id"]}/discount", { voucher_code: voucher.code })
      points = -> { customer.customer_loyalty_point.reload.current_points }
      order = pay(order["id"], order["total"])["data"]
      before = points.call
      expect(voucher.reload.can_redeem?).to be(false)

      # 25 points were earned on 29.00 paid.
      refund(order, "14.50")
      expect(points.call).to eq(before - 12)
      expect(voucher.reload.can_redeem?).to be(false)

      refund(order, "14.50")
      expect(points.call).to eq(before - 25)
      expect(voucher.reload.can_redeem?).to be(true)
    end
  end

  describe "live updates", type: :channel do
    it "tells the restaurant's screens after a change, and only accepts a fresh ticket" do
      ticket = data(:post, "live-ticket", as_user: cashier)["ticket"]
      verified = ApplicationCable::Connection.verifier.verified(ticket, purpose: :pos_live)
      expect(verified).to eq(restaurant.id)
      travel 2.minutes do
        expect(ApplicationCable::Connection.verifier.verified(ticket, purpose: :pos_live)).to be_nil
      end

      expect { order_with }.to have_broadcasted_to(restaurant.id).from_channel(PosChannel).at_least(:once)
    end

    it "does not lose a sale when the live channel is down" do
      allow(PosChannel).to receive(:broadcast_to).and_raise(Errno::ECONNREFUSED)
      expect(order_with["total"]).to eq("11.6")
    end
  end

  it "lists the paid orders of one shift, with its refunds and free orders, or finds one by number" do
    numbers = ->(**filter) { data(:get, "orders", { status: "paid", **filter }).map { |order| order["number"] } }

    first = open_shift
    old = paid_order
    kept = paid_order
    data(:post, "shifts/#{first["id"]}/close", { counted_cash: 100 })

    travel_to 1.hour.from_now do
      second = open_shift
      free = order_with
      data(:put, "orders/#{free["id"]}/discount", { discount_type: "percentage", discount_value: 100, reason: "Birthday" })
      expect(pay(free["id"], 0)["data"]).to include("status" => "paid", "payments" => [])
      refund(old, 1)

      expect(numbers.(shift_id: first["id"])).to contain_exactly(old["number"], kept["number"])
      expect(numbers.(shift_id: second["id"])).to contain_exactly(old["number"], free["number"])
    end

    expect(numbers.(number: kept["number"])).to eq([ kept["number"] ])
    call(:get, "orders", { status: "paid", shift_id: create(:restaurant).id })
    expect(response).to have_http_status(:not_found)
  end
end
