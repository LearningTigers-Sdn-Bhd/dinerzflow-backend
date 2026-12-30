# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2::Pos::Orders", type: :request do
  let(:restaurant) { create(:restaurant) }
  let(:config) { { service_charge_rate: 10, tax_rate: 6 } }
  let!(:feature) { create(:restaurant_feature, restaurant: restaurant, feature: :native_pos, config: config) }
  let(:manager) { create(:user).tap { |user| create(:restaurant_user, restaurant: restaurant, user: user, role: :admin) } }
  let(:cashier) { create(:user).tap { |user| create(:restaurant_user, restaurant: restaurant, user: user, role: :member) } }
  let(:item) { create(:pos_item, restaurant: restaurant, name: "Nasi Lemak", price: 12.90) }
  let(:table) { create(:table, section: create(:section, restaurant: restaurant)) }

  def call(verb, path, params = {}, as_user: cashier)
    params = { restaurant_id: restaurant.public_id, **params }
    public_send(verb, "/api/v2/pos/#{path}", params: verb == :get ? params : params.to_json,
      headers: Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json", "Content-Type" => "application/json" }, as_user))
    JSON.parse(response.body)
  end

  def data(...) = call(...).fetch("data")
  def error(...) = call(...).dig("errors", 0, "message")
  def open_shift(cash = 100) = data(:post, "shifts", { opening_cash: cash })
  def pay(id, amount, method: "cash", key: SecureRandom.uuid, **extra)
    call(:post, "orders/#{id}/payments", { payment_method: method, amount: amount, idempotency_key: key, **extra })
  end

  def order_with(quantity: 1, **attributes)
    id = data(:post, "orders", { table_id: table.id, **attributes }).fetch("id")
    data(:post, "orders/#{id}/lines", { item_id: item.id, quantity: quantity })
  end

  it "opens an order with rates from the restaurant config", openapi: { summary: "Open POS Order" } do
    body = data(:post, "orders", { table_id: table.id, guests: 3 })

    expect(response).to have_http_status(:created)
    expect(body).to include("number" => 1, "status" => "open", "guests" => 3, "service_charge_rate" => "10.0", "tax_rate" => "6.0")
    expect(data(:post, "orders")).to include("number" => 2)
  end

  it "adds service charge and tax on the net amount, and never taxes the service charge", openapi: { summary: "Add POS Order Item" } do
    order = order_with(quantity: 2)

    expect(order).to include("subtotal" => "25.8", "service_charge_amount" => "2.58", "tax_amount" => "1.55", "total" => "29.93")
  end

  it "charges no service charge on takeaway" do
    expect(order_with(order_type: "takeaway", table_id: nil)).to include("service_charge_amount" => "0.0", "total" => "13.67")
  end

  it "merges the same item and rejects a quantity below one" do
    id = order_with["id"]
    expect(data(:post, "orders/#{id}/lines", { item_id: item.id })["lines"].map { |line| line["quantity"] }).to eq([ 2 ])
    expect(error(:post, "orders/#{id}/lines", { item_id: item.id, quantity: -1 })).to eq("Quantity must be at least 1.")
  end

  it "prices modifiers from the menu and enforces the group limits" do
    item.update!(modifier_groups: [
      { name: "Size", min: 1, max: 1, options: [ { name: "Regular", price: 0 }, { name: "Large", price: "3.50" } ] }
    ])
    id = data(:post, "orders")["id"]

    expect(error(:post, "orders/#{id}/lines", { item_id: item.id })).to eq("Size: choose 1 option(s).")
    line = data(:post, "orders/#{id}/lines", { item_id: item.id, modifiers: [ { group: "Size", option: "Large", price: 0 } ] })["lines"].first
    expect(line["unit_price"]).to eq("16.4")
    expect(error(:post, "orders/#{id}/lines", { item_id: item.id, modifiers: [ { group: "Size", option: "Huge" } ] })).to be_present
  end

  it "refuses a sold out item" do
    data(:patch, "items/#{item.id}/availability", { is_available: false })
    id = data(:post, "orders")["id"]

    expect(error(:post, "orders/#{id}/lines", { item_id: item.id })).to eq("Nasi Lemak is sold out.")
  end

  it "sends new items to the kitchen and follows them until served", openapi: { summary: "Send POS Order To Kitchen" } do
    order = order_with
    data(:post, "orders/#{order["id"]}/fire")

    ticket = data(:get, "kitchen-lines").sole
    expect(ticket).to include("name" => "Nasi Lemak", "status" => "sent")
    data(:patch, "kitchen-lines/#{ticket["id"]}", { status: "served" })
    expect(data(:get, "kitchen-lines")).to eq([])
    expect(error(:patch, "orders/#{order["id"]}/lines/#{ticket["id"]}", { quantity: 5 })).to include("Void it instead")
  end

  it "needs a manager and a reason to void an item the kitchen has" do
    order = order_with
    data(:post, "orders/#{order["id"]}/fire")
    path = "orders/#{order["id"]}/lines/#{order["lines"][0]["id"]}"

    call(:delete, path, { reason: "Wrong dish" })
    expect(response).to have_http_status(:forbidden)
    expect(error(:delete, path, as_user: manager)).to eq("Give a reason.")
    voided = data(:delete, path, { reason: "Wrong dish" }, as_user: manager)
    expect(voided).to include("total" => "0.0")
    expect(voided["lines"][0]).to include("status" => "voided", "void_reason" => "Wrong dish")
  end

  describe "payment" do
    it "refuses money while no shift is open" do
      expect(pay(order_with["id"], 5).dig("errors", 0, "message")).to include("Open a shift")
    end

    it "splits the tender, rounds only the cash and settles", openapi: { summary: "Pay POS Order" } do
      open_shift
      order = order_with(quantity: 2)

      expect(pay(order["id"], 20, method: "card")["data"]).to include("status" => "open", "balance" => "9.93")
      paid = pay(order["id"], "9.93", tendered: 20)["data"]

      expect(paid).to include("status" => "paid", "balance" => "0.0")
      expect(paid["payments"].last).to include("rounding" => "0.02", "change" => "10.05")
      expect(paid["lines"][0]["status"]).to eq("sent")
      expect(PosShift.last.cash_in_drawer).to eq(BigDecimal("109.95"))
    end

    it "takes a retried payment once" do
      open_shift
      id = order_with["id"]
      2.times { pay(id, 5, method: "card", key: "same") }

      expect(PosPayment.count).to eq(1)
    end

    it "refuses overpayment, short cash and an unknown method" do
      open_shift
      id = order_with["id"]

      expect(pay(id, 500).dig("errors", 0, "message")).to include("more than the balance")
      expect(pay(id, 10, tendered: 5).dig("errors", 0, "message")).to include("Cash received is less")
      expect(pay(id, 10, method: "iou")["errors"]).to be_present
      expect(pay(id, "NaN")["errors"]).to be_present
      expect(PosPayment.count).to eq(0)
    end

    it "refunds to the original tender up to what is left", openapi: { summary: "Refund POS Order" } do
      open_shift
      order = order_with
      payment = pay(order["id"], order["total"], method: "card")["data"]["payments"][0]
      path = "orders/#{order["id"]}/refunds"
      refund = ->(amount, user) { call(:post, path, { payment_id: payment["id"], amount: amount, reason: "Cold", idempotency_key: SecureRandom.uuid }, as_user: user) }

      refund.(5, cashier)
      expect(response).to have_http_status(:forbidden)
      expect(refund.(5, manager)["data"]).to include("refunded_amount" => "5.0", "status" => "paid", "balance" => "0.0")
      expect(refund.(10, manager).dig("errors", 0, "message")).to eq("Only 9.96 is left to refund on this payment.")
    end

    it "will not void a part paid order, or let its bill drop below the payment" do
      open_shift
      order = order_with
      pay(order["id"], 5, method: "card")

      expect(error(:post, "orders/#{order["id"]}/void")).to include("Refund the payments")
      expect(error(:delete, "orders/#{order["id"]}/lines/#{order["lines"][0]["id"]}")).to include("cannot go below")
      expect(PosOrderLine.count).to eq(1)
    end
  end

  it "splits items to a new bill", openapi: { summary: "Split POS Order" } do
    order = order_with(quantity: 3)
    line_id = order["lines"][0]["id"]

    target = data(:post, "orders/#{order["id"]}/split", { lines: [ { id: line_id, quantity: 1 } ] })
    expect(target).to include("subtotal" => "12.9", "number" => 2)
    expect(target["table"]["id"]).to eq(table.id)
    expect(PosOrder.find_by(public_id: order["id"]).subtotal).to eq(BigDecimal("25.8"))
    expect(error(:post, "orders/#{order["id"]}/split", { lines: [ { id: line_id, quantity: 2 } ] })).to include("Leave at least one item")
    expect(PosOrder.count).to eq(2)
  end

  it "lets only a manager discount", openapi: { summary: "Discount POS Order" } do
    path = "orders/#{order_with(quantity: 2)["id"]}/discount"
    discount = { discount_type: "percentage", discount_value: 50, reason: "Staff meal" }

    call(:put, path, discount)
    expect(response).to have_http_status(:forbidden)
    expect(data(:put, path, discount, as_user: manager)).to include("discount_amount" => "12.9", "total" => "14.96")
    expect(call(:put, path, discount.merge(discount_value: 150), as_user: manager)["errors"]).to be_present
    expect(error(:delete, path)).to include("Ask a manager")
    expect(data(:delete, path, as_user: manager)).to include("discount_amount" => "0.0")
  end

  describe "customer voucher" do
    let(:customer) { create(:customer, restaurant: restaurant) }
    let(:voucher) { create(:voucher, :fixed, restaurant: restaurant, valid_from: 1.day.ago) }
    let!(:customer_voucher) { create(:customer_voucher, customer: customer, voucher: voucher) }

    it "discounts the bill and is redeemed only when the bill is paid" do
      open_shift
      id = order_with["id"]
      order = data(:put, "orders/#{id}/discount", { voucher_code: customer_voucher.code })

      expect(order).to include("discount_amount" => "5.0", "voucher_code" => customer_voucher.code)
      expect(order["customer"]["name"]).to eq(customer.name)
      expect(customer_voucher.redeem_count).to eq(0)

      pay(id, order["balance"], method: "ewallet")
      expect(customer_voucher.redemptions.sole.final_transaction_amount).to eq(BigDecimal("7.9"))
    end

    it "refuses a voucher from another restaurant or one used on another open order" do
      foreign = create(:customer_voucher, voucher: create(:voucher, :fixed), customer: create(:customer))
      data(:put, "orders/#{order_with["id"]}/discount", { voucher_code: customer_voucher.code })
      path = "orders/#{order_with["id"]}/discount"

      expect(error(:put, path, { voucher_code: foreign.code })).to eq("Voucher not found.")
      expect(error(:put, path, { voucher_code: customer_voucher.code })).to include("another open order")
    end
  end

  it "lists open orders for the floor and paginates paid ones", openapi: { summary: "List POS Orders" } do
    open_shift
    order = order_with
    pay(order["id"], order["total"], method: "card")
    order_with

    expect(data(:get, "orders").map { |row| row["number"] }).to eq([ 2 ])
    paid = call(:get, "orders", { status: "paid", page: 1 })
    expect(paid["data"].map { |row| row["number"] }).to eq([ 1 ])
    expect(paid["meta"]).to include("total_count" => 1, "total_pages" => 1)
  end

  it "keeps other restaurants and disabled restaurants out" do
    order = order_with
    outsider = create(:user)
    call(:get, "orders/#{order["id"]}", as_user: outsider)
    expect(response).to have_http_status(:forbidden)

    foreign_item = create(:pos_item)
    call(:post, "orders/#{order["id"]}/lines", { item_id: foreign_item.id })
    expect(response).to have_http_status(:not_found)

    feature.update!(is_enabled: false)
    call(:post, "orders")
    expect(response).to have_http_status(:forbidden)
  end

  it "can still purge a restaurant with POS history" do
    open_shift
    order = order_with
    payment = pay(order["id"], order["total"])["data"]["payments"][0]
    call(:post, "orders/#{order["id"]}/refunds", { payment_id: payment["id"], amount: 1, reason: "x", idempotency_key: "r" }, as_user: manager)

    expect { Restaurant.find(restaurant.id).destroy! }.to change(PosOrder, :count).to(0)
  end
end
