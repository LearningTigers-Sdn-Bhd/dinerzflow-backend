# frozen_string_literal: true

require "rails_helper"
require "support/pos_helpers"

RSpec.describe "Api::V2::Pos offline sales", type: :request do
  include_context "with a POS restaurant"

  let(:sold_at) { 2.hours.ago.change(usec: 0) }
  let(:sale) do
    { id: SecureRandom.uuid, receipt: "A-1", sold_at: sold_at.iso8601, order_type: "dine_in", service_charge_rate: "10.0", tax_rate: "6.0",
      total: "23.20", payment_method: "cash", tendered: "50",
      lines: [ { item_id: item.id, name: "Nasi Lemak", quantity: 2, unit_price: "10.0", modifiers: [] } ] }
  end

  # The till was open when it sold.
  def shift_since(time)
    travel_to(time) { open_shift }
  end

  it "records the sale once, at the time it was sold, and keeps it off the kitchen screen" do
    shift_since(3.hours.ago)
    rice = restaurant.pos_ingredients.create!(name: "Rice", unit: "g", stock: 1000)
    item.pos_recipe_lines.create!(pos_ingredient: rice, quantity: 200)
    item.update!(is_available: false)

    order = data(:post, "offline-sales", sale, as_user: cashier)
    expect(order).to include("status" => "paid", "total" => "23.2", "note" => "Sold offline, receipt A-1")
    expect(Time.iso8601(order["closed_at"])).to eq(sold_at)
    expect(order["payments"].sole).to include("amount" => "23.2", "change" => "26.8")
    expect(rice.reload.stock).to eq(600)
    expect(data(:get, "kitchen-lines")).to be_empty

    expect(data(:post, "offline-sales", sale, as_user: cashier)["id"]).to eq(order["id"])
    expect(restaurant.pos_orders.count).to eq(1)
    expect(rice.reload.stock).to eq(600)
  end

  it "marks prices that the menu does not have, and accepts a dish deleted since" do
    shift_since(3.hours.ago)
    lines = [ { item_id: item.id, name: "Nasi Lemak", quantity: 1, unit_price: "1.0" }, { item_id: 0, name: "Old dish", quantity: 1, unit_price: "9.0" } ]
    order = data(:post, "offline-sales", { **sale, lines: lines, total: "11.60" })
    expect(order["note"]).to include("Not as on the menu: Nasi Lemak, Old dish")
  end

  it "shows managers what a till charged less than the menu, also through the rates" do
    shift_since(3.hours.ago)
    cheap = { **sale, service_charge_rate: "0", tax_rate: "0", total: "1.00",
              lines: [ { item_id: item.id, name: "Nasi Lemak", quantity: 1, unit_price: "1.0" } ] }
    data(:post, "offline-sales", cheap, as_user: cashier)
    expect(PosAuditLog.sole).to have_attributes(action: "offline_price", user: cashier, amount: BigDecimal("10.6"),
      detail: "Nasi Lemak, service charge 0.0% instead of 10.0%, tax 0.0% instead of 6.0%")
    data(:post, "offline-sales", { **sale, id: SecureRandom.uuid }, as_user: cashier)
    expect(PosAuditLog.count).to eq(1)
    expect(error(:post, "offline-sales", { **sale, id: SecureRandom.uuid, payment_method: 4 })).to include("how the customer pays")
  end

  it "accepts the happy hour price of the moment of the sale" do
    shift_since(2.days.ago)
    noon = Time.current.in_time_zone(restaurant.timezone).yesterday.noon
    restaurant.pos_promotions.create!(name: "Lunch", percent_off: 50, starts_at: "11:00", ends_at: "13:00")
    lines = [ { item_id: item.id, name: "Nasi Lemak", quantity: 1, unit_price: "5.0" } ]
    data(:post, "offline-sales", { **sale, sold_at: noon.iso8601, lines: lines, total: "5.80" })
    expect(PosAuditLog.count).to eq(0)
    data(:post, "offline-sales", { **sale, id: SecureRandom.uuid, sold_at: (noon + 5.hours).iso8601, lines: lines, total: "5.80" })
    expect(PosAuditLog.sole.amount).to eq(BigDecimal("5.8"))
  end

  it "counts the cash in the shift that took it, also when that one is closed, and rounds as the till did" do
    morning = travel_to(5.hours.ago) { open_shift }
    travel_to(1.hour.ago) { data(:post, "shifts/#{morning["id"]}/close", { counted_cash: "123.21" }) }
    evening = open_shift
    lines = [ { item_id: item.id, name: "Nasi Lemak", quantity: 2, unit_price: "10.01" } ]
    order = data(:post, "offline-sales", { **sale, lines: lines, total: "23.22", rounding: "0", sold_by: "Ben", register_id: morning["register"]["id"] })
    expect(order["note"]).to include("Sold by Ben", "Added after the shift was closed")
    expect(PosPayment.sole).to have_attributes(pos_shift_id: morning["id"], rounding: 0)
    expect(PosShift.find(morning["id"]).variance).to eq(BigDecimal("-0.01"))
    expect(PosShift.find(evening["id"]).cash_in_drawer).to eq(100)
    expect(error(:post, "offline-sales", { **sale, id: SecureRandom.uuid, rounding: "5" })).to include("rounding")
  end

  it "refuses a tax or service charge that cannot exist" do
    open_shift
    [ { tax_rate: "-100" }, { service_charge_rate: "101" }, { tax_rate: nil } ].each do |rate|
      expect(error(:post, "offline-sales", { **sale, **rate })).to be_present
    end
    expect(PosOrder.count).to eq(0)
  end

  it "flags a sale without the option that the dish needs, and one under another name" do
    shift_since(3.hours.ago)
    item.update!(modifier_groups: [ { name: "Size", min: 1, max: 1, options: [ { name: "Large", price: 5 } ] } ])
    log = lambda do |line, total|
      data(:post, "offline-sales", { **sale, id: SecureRandom.uuid, lines: [ { item_id: item.id, quantity: 1, **line } ], total: total })
      PosAuditLog.order(:id).pluck(:detail)
    end
    large = [ { group: "Size", option: "Large", price: "5" } ]

    expect(log.call({ name: "Nasi Lemak", unit_price: "15.0", modifiers: large }, "17.40")).to eq([])
    expect(log.call({ name: "Nasi Lemak", unit_price: "10.0", modifiers: [] }, "11.60")).to eq([ "Nasi Lemak" ])
    expect(PosAuditLog.sole.amount).to eq(BigDecimal("5.8"))
    expect(log.call({ name: "Lobster", unit_price: "15.0", modifiers: large }, "17.40").last).to eq("Lobster sold as Nasi Lemak")
  end

  it "uses the shift the till had when its clock is behind, but not one that was over long before" do
    morning = shift_since(2.hours.ago)
    early = { **sale, sold_at: 125.minutes.ago.iso8601, shift_id: morning["id"] }
    travel_to(1.hour.ago) { data(:post, "shifts/#{morning["id"]}/close", { counted_cash: "123.20" }) }
    now = open_shift
    data(:post, "offline-sales", early)
    expect(PosPayment.last.pos_shift_id).to eq(morning["id"])
    expect(PosAuditLog.count).to eq(0)

    data(:post, "offline-sales", { **early, id: SecureRandom.uuid, sold_at: 30.minutes.ago.iso8601 })
    expect(PosPayment.last.pos_shift_id).to eq(now["id"])
    expect(PosAuditLog.sole).to have_attributes(action: "offline_price", detail: a_string_including("No shift was open"))
  end

  it "prefers the shift of the time over one that was closed just before, and never uses another till's" do
    morning = shift_since(5.hours.ago)
    travel_to(2.hours.ago) { data(:post, "shifts/#{morning["id"]}/close", { counted_cash: "100" }) }
    evening = shift_since(115.minutes.ago)
    stale = { **sale, sold_at: 110.minutes.ago.iso8601, shift_id: morning["id"], register_id: morning["register"]["id"] }
    data(:post, "offline-sales", stale)
    expect(PosPayment.last.pos_shift_id).to eq(evening["id"])
    expect(PosAuditLog.sole.detail).to include("just after a shift was closed")

    bar = data(:post, "registers", { name: "Bar" })
    other = travel_to(3.hours.ago) { open_shift(register_id: bar["id"]) }
    data(:post, "offline-sales", { **stale, id: SecureRandom.uuid, sold_at: 1.hour.ago.iso8601, shift_id: other["id"] })
    expect(PosPayment.last.pos_shift_id).to eq(evening["id"])
  end

  it "saves nothing when the sale cannot be recorded" do
    expect(error(:post, "offline-sales", sale)).to include("Open a shift")
    open_shift
    expect(error(:post, "offline-sales", { **sale, total: "20.00" })).to include("does not match")
    expect(error(:post, "offline-sales", { **sale, sold_at: 1.month.ago.iso8601 })).to include("too old")
    expect(error(:post, "offline-sales", { **sale, id: "1" })).to include("needs an id")
    expect(restaurant.pos_orders.count).to eq(0)
  end
end
