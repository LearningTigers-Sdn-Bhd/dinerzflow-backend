# frozen_string_literal: true

require "rails_helper"
require "support/pos_helpers"

RSpec.describe "Api::V2::Pos promotions, menu hours and import", type: :request do
  include_context "with a POS restaurant"

  # Tuesday 5 January 2027, on the clock of the restaurant.
  def at(clock, day: 5, &) = travel_to(ActiveSupport::TimeZone["Asia/Kuala_Lumpur"].parse("2027-01-#{day} #{clock}"), &)

  before { restaurant.update!(timezone: "Asia/Kuala_Lumpur") }

  it "cuts the price only during the happy hour, and keeps what was ordered then" do
    data(:post, "promotions", { name: "Happy hour", percent_off: 25, days: [ 2 ], starts_at: "17:00", ends_at: "19:00" })
    order = at("18:59") { order_with(quantity: 2) }
    expect(order).to include("subtotal" => "15.0")
    expect(order["lines"].sole).to include("promotion" => "Happy hour", "unit_price" => "7.5")

    order = at("19:00") { data(:post, "orders/#{order["id"]}/lines", { item_id: item.id }) }
    expect(order).to include("subtotal" => "25.0")
    expect(order["lines"].size).to eq(2)
    expect(at("18:00", day: 6) { data(:get, "categories")[0]["items"][0] }).to include("price" => "10.0", "current_price" => "10.0")
    expect(at("18:00") { data(:get, "categories")[0]["items"][0] }).to include("current_price" => "7.5")
  end

  it "counts the hours after midnight as the evening before, and gives the better promotion only" do
    create(:pos_item, restaurant: restaurant)
    data(:post, "promotions", { name: "Late", percent_off: 50, days: [ 2 ], starts_at: "22:00", ends_at: "02:00" })
    data(:post, "promotions", { name: "Always", percent_off: 10 })

    expect(at("01:30", day: 6) { order_with["subtotal"] }).to eq("5.0")
    expect(at("01:30", day: 5) { order_with["subtotal"] }).to eq("9.0")
  end

  it "lets only managers set promotions, with sensible values" do
    call(:post, "promotions", { name: "Free", percent_off: 100 }, as_user: cashier)
    expect(response).to have_http_status(:forbidden)
    [ { percent_off: 101 }, { starts_at: "17:00" }, { starts_at: "25:00", ends_at: "26:00" }, { days: [] } ].each do |bad|
      call(:post, "promotions", { name: "Bad", percent_off: 10, **bad })
      expect(response).to have_http_status(:unprocessable_content), bad.to_s
    end
  end

  describe "importing a menu" do
    it "adds and updates dishes, and leaves columns alone that are not in the file" do
      item.update!(is_available: false)
      csv = "\uFEFFCategory,Name,Price,Name (Chinese)\n#{item.pos_category.name},nasi lemak,\"RM 1,012.50\",椰浆饭\nDrinks,Teh Tarik,4.20,\n,,,\n"
      expect(data(:post, "menu-import", { csv: csv })).to eq("created" => 1, "updated" => 1)
      expect(item.reload).to have_attributes(price: 1012.5, translations: { "zh" => "椰浆饭" }, is_available: false)
      expect(restaurant.pos_items.find_by!(name: "Teh Tarik").pos_category.name).to eq("Drinks")
    end

    it "changes nothing when one row is wrong" do
      message = error(:post, "menu-import", { csv: "Category,Name,Price\nDrinks,Kopi,3\nDrinks,Teh,cheap\n" })
      expect(message).to include("Nothing was imported", "Row 3")
      expect(restaurant.pos_categories.where(name: "Drinks")).to be_empty
      expect(error(:post, "menu-import", { csv: "Name\nKopi\n" })).to include("Category and Price")
    end
  end
end
