# frozen_string_literal: true

require "rails_helper"
require "support/pos_helpers"

RSpec.describe "Api::V2::Pos purchasing", type: :request do
  include_context "with a POS restaurant"

  let(:rice) { restaurant.pos_ingredients.create!(name: "Rice", unit: "g", stock: 1000, unit_cost: 0.004) }
  let(:eggs) { restaurant.pos_ingredients.create!(name: "Egg", unit: "pcs", stock: 0) }
  let(:supplier) { data(:post, "suppliers", { name: "Pasar Borong", phone: "012-3456789" }) }

  def order(lines = [ { ingredient_id: rice.id, quantity: 1000, total_cost: 6 }, { ingredient_id: eggs.id, quantity: 30, total_cost: 15 } ])
    data(:post, "purchase-orders", { supplier_id: supplier["id"], lines: lines })
  end

  it "adds stock when it arrives, not when it is ordered, and only once" do
    purchase = order
    expect(purchase).to include("status" => "ordered", "total" => "21.0")
    expect(rice.reload.stock).to eq(1000)

    egg_line = purchase["lines"].find { |line| line["name"] == "Egg" }
    received = data(:post, "purchase-orders/#{purchase["id"]}/receive", { lines: [ { id: egg_line["id"], quantity: 20 } ] })
    expect(received["status"]).to eq("received")
    expect(rice.reload).to have_attributes(stock: 2000, unit_cost: 0.005)
    expect(eggs.reload).to have_attributes(stock: 20, unit_cost: 0.5)

    expect(error(:post, "purchase-orders/#{purchase["id"]}/receive")).to include("already received")
    expect(error(:post, "purchase-orders/#{purchase["id"]}/cancel")).to include("already received")
    expect(rice.reload.stock).to eq(2000)
  end

  it "receives nothing when one quantity is wrong" do
    purchase = order
    expect(error(:post, "purchase-orders/#{purchase["id"]}/receive", { lines: [ { id: purchase["lines"][1]["id"], quantity: "-1" } ] })).to include("zero or more")
    expect(rice.reload.stock).to eq(1000)
    expect(data(:get, "purchase-orders").sole["status"]).to eq("ordered")
  end

  it "keeps the name of an ingredient that was deleted" do
    purchase = order
    eggs.destroy!
    expect(data(:post, "purchase-orders/#{purchase["id"]}/receive")["lines"].pluck("name")).to eq(%w[Rice Egg])
  end

  it "refuses empty and repeated lines, and staff of other restaurants" do
    call(:post, "purchase-orders", { supplier_id: supplier["id"], lines: [] })
    expect(response).to have_http_status(:unprocessable_content)
    line = { ingredient_id: rice.id, quantity: 1 }
    expect(error(:post, "purchase-orders", { supplier_id: supplier["id"], lines: [ line, line ] })).to include("once")

    stranger = create(:pos_item).restaurant.pos_ingredients.create!(name: "Rice", unit: "g")
    call(:post, "purchase-orders", { supplier_id: supplier["id"], lines: [ { ingredient_id: stranger.id, quantity: 1 } ] })
    expect(response).to have_http_status(:not_found)
    call(:get, "suppliers", as_user: cashier)
    expect(response).to have_http_status(:forbidden)
    order
    expect(error(:delete, "suppliers/#{supplier["id"]}")).to include("must stay")
  end
end
