# frozen_string_literal: true

# A restaurant with the POS on, its staff, and short calls to the POS API.
RSpec.shared_context "with a POS restaurant" do
  include ActiveSupport::Testing::TimeHelpers

  let(:restaurant) { create(:restaurant) }
  let(:config) { { service_charge_rate: 10, tax_rate: 6 } }
  let!(:feature) { create(:restaurant_feature, restaurant: restaurant, feature: :native_pos, config: config) }
  let(:manager) { create(:user).tap { |user| create(:restaurant_user, restaurant: restaurant, user: user, role: :admin) } }
  let(:cashier) { create(:user).tap { |user| create(:restaurant_user, restaurant: restaurant, user: user, role: :member) } }
  let(:item) { create(:pos_item, restaurant: restaurant, name: "Nasi Lemak", price: 10) }
  let(:table) { create(:table, section: create(:section, restaurant: restaurant)) }

  def call(verb, path, params = {}, as_user: manager)
    params = { restaurant_id: restaurant.public_id, **params }
    public_send(verb, "/api/v2/pos/#{path}", params: verb == :get ? params : params.to_json,
      headers: Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json", "Content-Type" => "application/json" }, as_user))
    JSON.parse(response.body)
  end

  def data(...) = call(...).fetch("data")
  def error(...) = call(...).dig("errors", 0, "message")
  def open_shift(**extra) = data(:post, "shifts", { opening_cash: 100, **extra })

  def pay(id, amount, method: "card", **extra)
    call(:post, "orders/#{id}/payments", { payment_method: method, amount: amount, idempotency_key: SecureRandom.uuid, **extra })
  end

  def refund(order, amount)
    data(:post, "orders/#{order["id"]}/refunds",
      { payment_id: order["payments"][0]["id"], amount: amount, reason: "Cold", idempotency_key: SecureRandom.uuid })
  end

  def order_with(quantity: 1, **attributes)
    id = data(:post, "orders", { table_id: table.id, **attributes }).fetch("id")
    data(:post, "orders/#{id}/lines", { item_id: item.id, quantity: quantity })
  end

  def paid_order(**)
    order = order_with(**)
    pay(order["id"], order["total"])["data"]
  end
end
