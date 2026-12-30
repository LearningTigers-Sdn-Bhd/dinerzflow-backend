# frozen_string_literal: true

require "rails_helper"
require "support/pos_helpers"

RSpec.describe "Api::V2::Pos::Einvoices", type: :request do
  include ActiveJob::TestHelper
  include_context "with a POS restaurant"

  let!(:profile) { create(:pos_einvoice_profile, restaurant: restaurant) }
  let(:host) { "https://preprod-api.myinvois.hasil.gov.my" }
  let(:json) { { "Content-Type" => "application/json" } }
  let(:sent) { [] }
  let(:buyer) do
    { name: "Aminah", tin: "IG12345678901", id_type: "NRIC", id_value: "900101-12-5566", email: "a@example.com",
      phone: "012-345 6789", address: "2 Jalan Dua", city: "Tawau", postcode: "91000", state_code: "12" }
  end

  before do
    open_shift
    stub_request(:post, "#{host}/connect/token").to_return(body: { access_token: "t" }.to_json, headers: json)
    stub_request(:post, "#{host}/api/v1.0/documentsubmissions").to_return do |request|
      document = JSON.parse(request.body)["documents"][0]
      raw = Base64.decode64(document["document"])
      expect(document["documentHash"]).to eq(Digest::SHA256.hexdigest(raw))
      sent << JSON.parse(raw)["Invoice"][0]
      { status: 202, headers: json, body: {
        submissionUid: "S", acceptedDocuments: [ { uuid: "U#{sent.size}", invoiceCodeNumber: document["codeNumber"] } ], rejectedDocuments: []
      }.to_json }
    end
    stub_request(:get, %r{#{host}/api/v1.0/documents/U\d+/details}).to_return(body: { status: "Valid", longId: "L" }.to_json, headers: json)
  end

  def issue(order, **changes)
    perform_enqueued_jobs { call(:post, "einvoices", { order_id: order["id"], buyer: buyer.merge(changes) }, as_user: cashier) }
  end

  def sync
    travel(3.minutes) { perform_enqueued_jobs { Pos::SyncEinvoicesJob.perform_now } }
  end

  def amount(document, key) = document["LegalMonetaryTotal"][0][key][0]["_"]

  it "sends a named e-invoice whose parts add up to the bill", openapi: { summary: "Issue POS E-Invoice" } do
    order = paid_order(quantity: 2)
    issue(order)
    expect(response).to have_http_status(:created)

    document = sent.sole
    # 20.00 food + 2.00 service charge (not taxed) + 1.20 tax.
    expect(amount(document, "TaxExclusiveAmount")).to eq(22.0)
    expect(amount(document, "PayableAmount")).to eq(23.2)
    taxes = document["TaxTotal"][0]["TaxSubtotal"].map { |row| [ row["TaxCategory"][0]["ID"][0]["_"], row["TaxableAmount"][0]["_"], row["TaxAmount"][0]["_"] ] }
    expect(taxes).to eq([ [ "02", 20.0, 1.2 ], [ "E", 2.0, 0.0 ] ])
    customer = document["AccountingCustomerParty"][0]["Party"][0]
    expect(customer["PartyIdentification"][1]["ID"][0]).to eq("_" => "900101125566", "schemeID" => "NRIC")
    expect(customer["Contact"][0]["Telephone"][0]["_"]).to eq("+60123456789")

    sync
    row = call(:get, "einvoices")["data"].sole
    expect(row).to include("status" => "valid", "share_url" => "https://preprod.myinvois.hasil.gov.my/U1/share/L")
    issue(order)
    expect(JSON.parse(response.body).dig("errors", 0, "message")).to include("already on an e-invoice")
  end

  it "checks the buyer, and frees the bill when LHDN rejects it" do
    order = paid_order
    expect(issue(order, tin: "123").dig("errors", 0, "message")).to include("TIN")
    expect(issue(order, city: "").dig("errors", 0, "message")).to include("all buyer details")

    stub_request(:post, "#{host}/api/v1.0/documentsubmissions").to_return(status: 202, headers: json, body: {
      acceptedDocuments: [], rejectedDocuments: [ { error: { message: "Bad", details: [ { message: "TIN not found" } ] } } ]
    }.to_json)
    issue(order)
    expect(PosEinvoice.sole).to have_attributes(status: "invalid", error: "TIN not found")
    expect(PosOrder.sole.pos_einvoice).to be_nil
  end

  it "looks a document up before sending it again when the answer was lost" do
    stub_request(:post, "#{host}/api/v1.0/documentsubmissions").to_timeout
    issue(paid_order)
    einvoice = PosEinvoice.sole
    expect(einvoice).to be_status_pending

    search = stub_request(:get, %r{#{host}/api/v1.0/documents/search})
      .to_return(body: { result: [ { internalId: einvoice.internal_id, uuid: "U9", submissionUID: "S9" } ] }.to_json, headers: json)
    sync
    expect(search).to have_been_requested.once
    expect(einvoice.reload).to have_attributes(status: "submitted", uuid: "U9")
    expect(WebMock).to have_requested(:post, "#{host}/api/v1.0/documentsubmissions").once
  end

  it "sends again after a failed login, because nothing reached LHDN" do
    stub_request(:post, "#{host}/connect/token").to_return(status: 400)
    issue(paid_order)
    expect(PosEinvoice.sole).to have_attributes(status: "pending", submitted_at: nil, error: a_string_including("Client ID"))

    stub_request(:post, "#{host}/connect/token").to_return(body: { access_token: "t" }.to_json, headers: json)
    sync
    expect(PosEinvoice.sole).to be_status_submitted
  end

  it "summarises last month once, leaving out big, refunded and named sales", openapi: { summary: "Consolidate POS E-Invoices" } do
    refunded = paid_order
    refund(refunded, refunded["total"])
    part = paid_order(quantity: 2)
    refund(part, "11.60")
    issue(paid_order)
    big = paid_order(quantity: 999)
    PosOrder.find_by!(public_id: big["id"]).update!(total: 10_000.01)
    plain = paid_order
    month = 1.month.ago.in_time_zone(restaurant.timezone)
    PosOrder.update_all(closed_at: month)
    sent.clear

    perform_enqueued_jobs { data(:post, "einvoices/consolidate", { month: month.strftime("%Y-%m") }) }
    document = sent.sole
    expect(document["InvoiceLine"].size).to eq(2)
    expect(amount(document, "PayableAmount")).to eq(23.2)
    expect(document["AccountingCustomerParty"][0]["Party"][0]["PartyIdentification"][0]["ID"][0]["_"]).to eq("EI00000000010")
    expect(data(:get, "einvoice-profile")["needs_own_einvoice"]).to eq([ PosOrder.find_by!(public_id: big["id"]).number ])

    expect(data(:post, "einvoices/consolidate", { month: month.strftime("%Y-%m") })).to eq([])
    expect(error(:post, "einvoices/consolidate", { month: Time.current.strftime("%Y-%m") })).to include("not over")

    # Only money returned after the summary needs a note.
    sync
    # The summary also lists the sales of others, so a diner does not get its address.
    get "/api/v2/public/pos/receipts/#{plain["id"]}"
    expect(response.parsed_body.dig("data", "order", "einvoice")).to be_nil
    refund(plain, "1.00")
    sync
    note = sent.last
    expect(sent.size).to eq(2)
    expect(note["InvoiceTypeCode"][0]["_"]).to eq("04")
    expect(note["BillingReference"][0]["InvoiceDocumentReference"][0]["UUID"][0]["_"]).to eq(PosEinvoice.consolidated.sole.uuid)
    expect(amount(note, "PayableAmount")).to eq(1.0)
  end

  it "cancels within 72 hours and frees the bill" do
    issue(paid_order)
    sync
    id = PosEinvoice.sole.id
    cancel = stub_request(:put, "#{host}/api/v1.0/documents/state/U1/state").to_return(body: "{}", headers: json)
    expect(error(:post, "einvoices/#{id}/cancel", { reason: "" })).to include("reason")
    travel(4.days) { expect(error(:post, "einvoices/#{id}/cancel", { reason: "Wrong buyer" })).to include("72 hours") }

    expect(data(:post, "einvoices/#{id}/cancel", { reason: "Wrong buyer" })["status"]).to eq("cancelled")
    expect(cancel).to have_been_requested.once
    expect(PosOrder.sole.pos_einvoice).to be_nil
  end

  it "lets a diner read the receipt and claim the e-invoice, without staff or customer details" do
    order = order_with(quantity: 2)
    data(:post, "orders/#{order["id"]}/fire")
    extra = data(:post, "orders/#{order["id"]}/lines", { item_id: item.id, note: "Staff meal" })
    data(:post, "orders/#{order["id"]}/fire")
    call(:delete, "orders/#{order["id"]}/lines/#{extra["lines"].last["id"]}", { reason: "Rude guest" })
    order = pay(order["id"], order["total"])["data"]
    get "/api/v2/public/pos/receipts/#{order["id"]}"
    expect(response.body).not_to include("Rude guest", "Staff meal", "voided\"")
    body = JSON.parse(response.body)["data"]
    expect(body).to include("can_claim_einvoice" => true, "restaurant_name" => restaurant.name)
    expect(body["order"]).not_to include("customer", "note")
    expect(body["order"]["payments"][0]).not_to have_key("reference")

    post "/api/v2/public/pos/receipts/#{order["id"]}/einvoice", params: { buyer: buyer }, as: :json
    expect(response).to have_http_status(:created)
    expect(JSON.parse(response.body)["data"]).to include("can_claim_einvoice" => false)

    get "/api/v2/public/pos/receipts/#{order_with["id"]}"
    expect(response).to have_http_status(:not_found)
  end

  it "keeps buyer identities out of the logs" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    expect(filter.filter("buyer" => { "name" => "Aminah" }, "tin" => "C1", "rating" => 5))
      .to eq("buyer" => "[FILTERED]", "tin" => "[FILTERED]", "rating" => 5)
  end

  it "never shows the secret, keeps it when left empty, and is for managers", openapi: { summary: "Update POS E-Invoice Profile" } do
    body = data(:patch, "einvoice-profile", { city: "Tawau", client_secret: "" })
    expect(body).to include("has_client_secret" => true, "details" => a_hash_including("city" => "Tawau"))
    expect(response.body).not_to include("\"secret\"")
    expect(profile.reload.client_secret).to eq("secret")

    call(:patch, "einvoice-profile", { tin: "12" })
    expect(response).to have_http_status(:unprocessable_content)
    call(:get, "einvoice-profile", as_user: cashier)
    expect(response).to have_http_status(:forbidden)
  end

  it "purges a restaurant with every kind of POS record" do
    order = paid_order
    issue(order)
    sync
    refund(order, "1.00")
    sync
    create(:pos_ingredient, restaurant: restaurant)
    expect(PosEinvoice.count).to eq(2)

    expect { Restaurant.find(restaurant.id).destroy! }.to change(PosEinvoice, :count).to(0)
  end
end
