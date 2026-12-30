# frozen_string_literal: true

require "rails_helper"
require "support/pos_helpers"

RSpec.describe "Api::V2::Pos staff log, void alerts, open items and bookings", type: :request do
  include_context "with a POS restaurant"

  let(:config) { { tax_rate: 0, service_charge_rate: 0 } }

  def actions = data(:get, "reports/sales")["actions"]

  it "remembers who voided, discounted and refunded" do
    open_shift
    order = order_with(quantity: 2)
    path = "orders/#{order["id"]}"
    data(:put, "#{path}/discount", { discount_type: "percentage", discount_value: "10", reason: "Friend" })
    expect(error(:delete, "#{path}/discount", as_user: cashier)).to include("Ask a manager")
    data(:delete, "#{path}/discount")
    data(:post, "#{path}/fire")
    data(:delete, "#{path}/lines/#{order["lines"][0]["id"]}", { reason: "Wrong table" })
    data(:post, "#{path}/void", { reason: "Left" })
    refund(paid_order, 4)

    expect(actions.map { |row| row.values_at("action", "detail", "amount", "reason", "user") }).to eq([
      [ "refund", "Card", "4.0", "Cold", manager.name ],
      [ "void_order", "Order #1", "0.0", "Left", manager.name ],
      [ "void_item", "2 x Nasi Lemak", "20.0", "Wrong table", manager.name ],
      [ "remove_discount", "10%", "2.0", "Friend", manager.name ],
      [ "discount", "10%", "2.0", "Friend", manager.name ]
    ])
    expect { PosAuditLog.first.update!(reason: "Changed") }.to raise_error(ActiveRecord::ReadOnlyRecord)
  end

  it "opens one bill when a free table is tapped twice" do
    open_table = -> { data(:post, "orders", { order_type: "dine_in", table_id: table.id })["id"] }
    first = open_table.call
    expect(open_table.call).to eq(first)
    data(:post, "orders/#{first}/lines", { item_id: item.id })
    expect(open_table.call).not_to eq(first)
    expect(data(:post, "orders", { order_type: "takeaway" })["id"]).not_to eq(data(:post, "orders", { order_type: "takeaway" })["id"])
  end

  it "remembers what a discount was worth in the end" do
    open_shift
    order = order_with
    path = "orders/#{order["id"]}"
    data(:put, "#{path}/discount", { discount_type: "percentage", discount_value: "50", reason: "Friend" })
    data(:post, "#{path}/lines", { item_id: item.id, quantity: 9 }, as_user: cashier)
    pay(order["id"], "50")
    expect(actions.map { |row| row.values_at("action", "amount") }).to eq([ [ "final_discount", "50.0" ], [ "discount", "5.0" ] ])
  end

  it "merges only bills with the same rates and no discount" do
    feature.update!(config: { service_charge_rate: 10, tax_rate: 0 })
    dine_in = order_with
    takeaway = data(:post, "orders", { order_type: "takeaway" })
    data(:post, "orders/#{takeaway["id"]}/lines", { item_id: item.id })
    expect(error(:post, "orders/#{takeaway["id"]}/merge", { order_id: dine_in["id"] })).to include("different service charge")
    other = data(:post, "orders", { order_type: "dine_in" })
    data(:post, "orders/#{other["id"]}/lines", { item_id: item.id })
    data(:put, "orders/#{other["id"]}/discount", { discount_type: "percentage", discount_value: "50", reason: "Friend" })
    expect(error(:post, "orders/#{other["id"]}/merge", { order_id: dine_in["id"] })).to include("Remove the discount on order ##{other["number"]}")
    data(:delete, "orders/#{other["id"]}/discount")
    expect(data(:post, "orders/#{other["id"]}/merge", { order_id: dine_in["id"] })["total"]).to eq("22.0")
  end

  it "never returns more cash than it took when a refund comes in parts" do
    open_shift
    item.update!(price: "1.06")
    order = order_with
    pay(order["id"], "1.06", method: "cash")
    paid = data(:get, "orders/#{order["id"]}")
    2.times { refund(paid, "0.53") }
    expect(PosPayment.refunds.sum("amount + rounding")).to eq(BigDecimal("1.05"))
    expect(PosShift.sole.cash_in_drawer).to eq(100)
  end

  it "takes payment for an order that the previous release wrote during an upgrade" do
    open_shift
    order = order_with
    PosOrder.update_all(business_date: nil, daily_number: nil)
    pay(order["id"], order["total"])
    expect(PosOrder.sole).to be_paid
  end

  it "returns the cash that came in, also when the rounding setting changed since" do
    open_shift
    item.update!(price: "1.02")
    pay(order_with["id"], "1.02", method: "cash")
    rounded = PosOrder.last
    feature.update!(config: { cash_rounding: false })
    item.update!(price: "1.03")
    pay(order_with["id"], "1.03", method: "cash")
    exact = PosOrder.last

    refund(data(:get, "orders/#{rounded.public_id}"), "1.02")
    feature.update!(config: { cash_rounding: true })
    refund(data(:get, "orders/#{exact.public_id}"), "1.03")
    expect(PosPayment.refunds.order(:id).map { |payment| payment.amount + payment.rounding }).to eq([ BigDecimal("1.00"), BigDecimal("1.03") ])
    expect(PosShift.sole.cash_in_drawer).to eq(100)
  end

  it "never puts cash back into the drawer for a refund" do
    open_shift
    item.update!(price: 2)
    order = order_with
    pay(order["id"], "2", method: "cash")
    paid = data(:get, "orders/#{order["id"]}")
    refund(paid, "1.03")
    feature.update!(config: { cash_rounding: false })
    refund(paid, "0.01")
    expect(PosPayment.refunds.order(:id).map { |payment| payment.amount + payment.rounding }).to eq([ BigDecimal("1.05"), 0 ])
    refund(paid, "0.96")
    expect(PosShift.sole.cash_in_drawer).to eq(100)
  end

  it "adds a dish once when the till sends it twice, and again for a new tap" do
    path = "orders/#{order_with["id"]}/lines"
    2.times { data(:post, path, { item_id: item.id, idempotency_key: "tap1" }) }
    expect(PosOrderLine.sum(:quantity)).to eq(2)
    data(:post, path, { item_id: item.id, idempotency_key: "tap2" })
    expect(PosOrderLine.sum(:quantity)).to eq(3)
    expect(data(:get, "orders")[0]["applied_keys"]).to eq(%w[tap1 tap2])
    2.times { data(:post, path, { name: "Corkage", price: "5", idempotency_key: "tap3" }) }
    expect(PosOrderLine.where(name: "Corkage").count).to eq(1)
  end

  it "moves cash once when the till sends it twice" do
    shift = open_shift
    2.times { data(:post, "shifts/#{shift["id"]}/movements", { kind: "paid_out", amount: 20, reason: "Ice", idempotency_key: "k" }) }
    expect(PosShift.sole.cash_in_drawer).to eq(80)
  end

  it "splits to a new bill, not to an empty one that somebody just opened" do
    order = order_with(quantity: 2)
    empty = PosOrder.create!(restaurant: restaurant, table: table, number: 50, business_date: Time.zone.today, daily_number: 50)
    target = data(:post, "orders/#{order["id"]}/split", { lines: [ { id: order["lines"][0]["id"], quantity: 1 } ] })
    expect(target["id"]).not_to eq(empty.public_id)
  end

  it "keeps a voided dish on the kitchen screen until the kitchen confirms" do
    order = order_with
    path = "orders/#{order["id"]}"
    data(:post, "#{path}/fire")
    line = data(:get, "kitchen-lines").sole
    data(:delete, "#{path}/lines/#{line["id"]}", { reason: "Changed mind" })
    expect(data(:get, "kitchen-lines").sole).to include("status" => "voided", "name" => "Nasi Lemak")

    data(:post, "kitchen-lines/#{line["id"]}/dismiss", as_user: cashier)
    expect(data(:get, "kitchen-lines")).to be_empty
  end

  it "does not alert the kitchen about dishes it never had or already served" do
    order = order_with
    data(:post, "orders/#{order["id"]}/fire")
    call(:patch, "kitchen-lines/#{order["lines"][0]["id"]}", { status: "served" })
    data(:post, "orders/#{order["id"]}/lines", { item_id: item.id })
    data(:post, "orders/#{order["id"]}/void", { reason: "Left" })
    expect(data(:get, "kitchen-lines")).to be_empty
  end

  it "lets only managers sell something that is not on the menu" do
    open_shift
    order = data(:post, "orders", { order_type: "takeaway" })
    lines = "orders/#{order["id"]}/lines"
    call(:post, lines, { name: "Corkage", price: "25" }, as_user: cashier)
    expect(response).to have_http_status(:forbidden)
    expect(error(:post, lines, { name: "Corkage", price: "0" })).to include("more than zero")
    expect(error(:post, lines, { name: " ", price: "5" })).to include("name")

    expect(data(:post, lines, { name: "Corkage", price: "25", quantity: 2 })).to include("total" => "50.0")
    expect(pay(order["id"], "50")["data"]).to include("status" => "paid")
    expect(actions.sole).to include("action" => "open_item", "detail" => "2 x Corkage", "amount" => "50.0")
  end

  it "totals each way of paying on the shift, and keeps the cash total from cashiers" do
    shift = open_shift
    paid_order
    order = order_with
    pay(order["id"], "10", method: "cash")
    data(:post, "shifts/#{shift["id"]}/close", { counted_cash: "110" }, as_user: cashier).then do |closed|
      expect(closed["payments"].pluck("payment_method")).to eq(%w[card])
      expect(closed).not_to have_key("expected_cash")
    end
    expect(data(:get, "shifts").sole["payments"]).to contain_exactly(
      { "payment_method" => "cash", "received" => "10.0", "refunded" => 0 },
      { "payment_method" => "card", "received" => "10.0", "refunded" => 0 }
    )
  end

  describe "bookings" do
    let(:customer) { create(:customer, restaurant: restaurant, name: "Aisyah") }
    let(:noon) { Time.utc(2027, 1, 5, 4) }

    before { restaurant.update!(timezone: "Asia/Kuala_Lumpur") }

    def book(start, **attributes)
      create(:reservation, customer: customer, start_time: start, end_time: start + 90.minutes, party_size: 4, tables: [ table ], **attributes)
    end

    it "shows today's bookings, and seats a party once on its own table" do
      create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation)
      travel_to(noon) do
        booking = book(noon + 1.hour)
        book(noon - 3.hours)
        book(noon + 1.day)
        book(noon + 5.hours, status: :cancelled)
        create(:reservation, start_time: noon, end_time: noon + 1.hour)
        expect(data(:get, "reservations", as_user: cashier).sole).to include(
          "id" => booking.public_id, "name" => "Aisyah", "party_size" => 4, "table_ids" => [ table.id ]
        )

        other = create(:table, section: table.section)
        expect(error(:post, "orders", { reservation_id: booking.public_id, table_id: other.id })).to include("another table")
        order = data(:post, "orders", { reservation_id: booking.public_id, table_id: table.id }, as_user: cashier)
        expect(order).to include("guests" => 4, "customer" => include("name" => "Aisyah"), "table" => include("id" => table.id))
        expect(booking.reload).to be_seated
        expect(error(:post, "orders", { reservation_id: booking.public_id, table_id: table.id })).to include("already seated")
        expect(PosOrder.count).to eq(1)
        expect(data(:get, "reservations")).to be_empty
      end
    end

    it "shows nothing when the restaurant does not take bookings, and never another restaurant's booking" do
      booking = book(1.hour.from_now)
      expect(data(:get, "reservations")).to be_empty
      booking.update!(customer: create(:customer))
      expect(error(:post, "orders", { reservation_id: booking.public_id, table_id: table.id })).to include("already seated")
    end
  end
end
