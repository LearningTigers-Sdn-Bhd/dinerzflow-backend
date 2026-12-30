# frozen_string_literal: true

require "rails_helper"
require "support/pos_helpers"

RSpec.describe "Api::V2::Pos::Stock", type: :request do
  include_context "with a POS restaurant"

  let(:rice) { create(:pos_ingredient, restaurant: restaurant, name: "Rice", stock: 1000, unit_cost: "0.01") }
  let(:egg) { create(:pos_ingredient, restaurant: restaurant, name: "Egg", unit: "pcs", stock: 10, unit_cost: "0.5") }

  before do
    groups = [ { name: "Extra", min: 0, max: 1, options: [ { name: "Egg", price: 1 } ] } ]
    call(:patch, "items/#{item.id}", {
      modifier_groups: groups,
      recipe: [ { ingredient_id: rice.id, quantity: 180 }, { ingredient_id: egg.id, quantity: 1, group: "Extra", option: "Egg" } ]
    })
    expect(response).to have_http_status(:ok)
  end

  def egg_order(quantity)
    id = data(:post, "orders", { table_id: table.id })["id"]
    data(:post, "orders/#{id}/lines", { item_id: item.id, quantity: quantity, modifiers: [ { group: "Extra", option: "Egg" } ] })
  end

  it "takes the recipe and the chosen options out of stock when the order goes to the kitchen" do
    order = egg_order(2)
    expect(rice.reload.stock).to eq(1000)

    data(:post, "orders/#{order["id"]}/fire")
    expect(rice.reload.stock).to eq(640)
    expect(egg.reload.stock).to eq(8)
    expect(PosOrderLine.sole.unit_cost).to eq(BigDecimal("2.3"))
  end

  it "puts stock back only when the manager says so, and only for what is left after a split" do
    order = egg_order(3)
    order = data(:post, "orders/#{order["id"]}/fire")
    line_id = order["lines"][0]["id"]
    target = data(:post, "orders/#{order["id"]}/split", { lines: [ { id: line_id, quantity: 1 } ] })

    call(:delete, "orders/#{order["id"]}/lines/#{line_id}", { reason: "Not cooked", restock: true })
    expect(egg.reload.stock).to eq(9)

    call(:post, "orders/#{target["id"]}/void", { reason: "Walked out" })
    expect(egg.reload.stock).to eq(9)
  end

  it "averages the cost of purchases and keeps a ledger", openapi: { summary: "Adjust POS Stock" } do
    data(:post, "ingredients/#{egg.id}/movements", { kind: "purchase", quantity: 30, unit_cost: "0.70" })
    expect(egg.reload).to have_attributes(stock: 40, unit_cost: BigDecimal("0.65"))

    call(:post, "ingredients/#{egg.id}/movements", { kind: "waste", quantity: 5 })
    expect(response).to have_http_status(:unprocessable_content)
    data(:post, "ingredients/#{egg.id}/movements", { kind: "waste", quantity: 5, reason: "Broken" })
    data(:post, "ingredients/#{egg.id}/movements", { kind: "stock_count", quantity: 34 })

    ledger = data(:get, "ingredients/#{egg.id}/movements")
    expect(ledger.map { |row| [ row["kind"], row["quantity"].to_f ] }).to eq([ [ "stock_count", -1.0 ], [ "waste", -5.0 ], [ "purchase", 30.0 ] ])
    expect(egg.reload.stock).to eq(34)
  end

  it "reports the food cost and flags low stock", openapi: { summary: "List POS Ingredients" } do
    open_shift
    order = egg_order(1)
    pay(order["id"], order["total"])
    report = data(:get, "reports/sales")
    expect(report).to include("food_cost" => "2.3", "gross_profit" => "8.7")

    data(:patch, "ingredients/#{egg.id}", { low_stock_threshold: 9 })
    expect(data(:get, "ingredients").to_h { |row| [ row["name"], row["is_low"] ] }).to eq("Egg" => true, "Rice" => false)
  end

  it "rejects a recipe for a missing option or another restaurant's ingredient, and keeps the old recipe" do
    [ { ingredient_id: egg.id, quantity: 1, group: "Extra", option: "Cheese" }, { ingredient_id: create(:pos_ingredient).id, quantity: 1 } ].each do |row|
      call(:patch, "items/#{item.id}", { recipe: [ row ] })
      expect(response).to have_http_status(:unprocessable_content)
    end
    expect(item.pos_recipe_lines.count).to eq(2)

    call(:delete, "ingredients/#{egg.id}")
    expect(response).to have_http_status(:unprocessable_content)
    call(:get, "ingredients", as_user: cashier)
    expect(response).to have_http_status(:forbidden)
  end

  it "stores a dish photo and refuses other files" do
    headers = Devise::JWT::TestHelpers.auth_headers({ "Accept" => "application/json" }, manager)
    upload = ->(content, name) do
      file = Rack::Test::UploadedFile.new(StringIO.new(content), "image/png", original_filename: name)
      put "/api/v2/pos/items/#{item.id}/image", params: { restaurant_id: restaurant.public_id, image: file }, headers: headers
      JSON.parse(response.body)
    end
    png = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")

    expect(upload.call(png, "dish.png").dig("data", "image_url")).to start_with("http://www.example.com/rails/active_storage")
    upload.call("<script>alert(1)</script>", "dish.png")
    expect(response).to have_http_status(:unprocessable_content)

    expect(data(:delete, "items/#{item.id}/image")["image_url"]).to be_nil
  end
end
