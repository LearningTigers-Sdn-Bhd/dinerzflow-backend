# frozen_string_literal: true

require "rails_helper"
require "support/pos_helpers"

RSpec.describe "Api::V2::Pos online payments", type: :request do
  include_context "with a POS restaurant"
  include ActiveJob::TestHelper

  let(:config) { { tax_rate: 0, service_charge_rate: 0, qr_ordering: true, qr_pay_first: true } }
  let(:api) { "https://api.razorpay.com/v1" }
  let!(:profile) do
    PosPaymentProfile.create!(restaurant: restaurant, enabled: true, key_id: "rzp_test_abc", key_secret: "secret", webhook_secret: "hook")
  end

  def json(body, status: 200) = { status: status, body: body.to_json }

  def stub_link(status: "created", id: "plink_1", sen: 1000, **extra)
    stub_request(:post, "#{api}/payment_links/").with(basic_auth: %w[rzp_test_abc secret])
      .to_return(json({ id: id, short_url: "https://rzp.io/i/#{id}", status: "created" }))
    stub_request(:get, "#{api}/payment_links/#{id}").to_return(json({
      id: id, status: status, currency: "MYR", amount_paid: status == "paid" ? sen : 0,
      payments: status == "paid" ? [ { payment_id: "pay_1", status: "captured", method: "duitnow", amount: sen } ] : nil, **extra
    }))
  end

  def start(order, **extra) = data(:post, "online-payments", { order_id: order["id"], **extra }, as_user: cashier)
  def check(online) = data(:get, "online-payments/#{online["id"]}", as_user: cashier)

  it "pays the bill only once the gateway has the money, and only once" do
    open_shift
    order = order_with
    stub_link
    online = start(order)
    expect(online).to include("status" => "pending", "url" => "https://rzp.io/i/plink_1", "amount" => "10.0")
    expect(a_request(:post, "#{api}/payment_links/").with(body: hash_including(amount: 1000, currency: "MYR"))).to have_been_made.once
    expect(start(order)["id"]).to eq(online["id"])
    expect(check(online)["status"]).to eq("pending")

    stub_link(status: "paid")
    expect(check(online)).to include("status" => "paid", "order" => include("status" => "paid"))
    check(online)
    expect(PosPayment.sole).to have_attributes(payment_method: "online", amount: 10, reference: "pay_1", user: cashier)
  end

  it "refuses staff who type in an online payment, and staff without the right to see the keys" do
    open_shift
    order = order_with
    expect(pay(order["id"], "10", method: "online").dig("errors", 0, "message")).to include("Only the gateway")
    expect(data(:get, "payment-profile", as_user: cashier)).to eq("enabled" => true, "test_mode" => true)
    shown = data(:get, "payment-profile")
    expect(shown).to include("key_id" => "rzp_test_abc", "has_key_secret" => true)
    expect(shown.to_s).not_to include("secret\"=>\"secret", "hook\"")
    call(:patch, "payment-profile", { enabled: false }, as_user: cashier)
    expect(response).to have_http_status(:forbidden)
    data(:patch, "payment-profile", { key_secret: "" })
    expect(profile.reload.key_secret).to eq("secret")
  end

  it "believes a webhook only with the right signature, and then asks the gateway" do
    open_shift
    order = order_with
    stub_link
    start(order)
    stub_link(status: "paid")
    body = { event: "payment_link.paid", payload: { payment_link: { entity: { id: "plink_1" } } } }.to_json
    path = "/api/v2/public/pos/payment-webhooks/#{profile.webhook_token}"

    perform_enqueued_jobs { post path, params: body, headers: { "Content-Type" => "application/json", "X-Razorpay-Signature" => "wrong" } }
    expect(response).to have_http_status(:bad_request)
    expect(PosPayment.count).to eq(0)

    signature = OpenSSL::HMAC.hexdigest("SHA256", "hook", body)
    2.times do
      perform_enqueued_jobs { post path, params: body, headers: { "Content-Type" => "application/json", "X-Razorpay-Signature" => signature } }
      expect(response).to have_http_status(:ok)
    end
    expect(PosOrder.sole).to be_paid
    expect(PosPayment.count).to eq(1)
  end

  it "keeps money that no bill could take in sight until staff handle it" do
    open_shift
    order = order_with
    stub_link
    online = start(order)
    pay(order["id"], "10", method: "cash")
    stub_link(status: "paid")
    Pos::SyncOnlinePaymentsJob.perform_now
    expect(PosOnlinePayment.sole).to be_pending

    travel(3.minutes) { Pos::SyncOnlinePaymentsJob.perform_now }
    expect(data(:get, "online-payments").sole).to include("error" => "This order is already paid.", "gateway_payment_id" => "pay_1")
    expect(PosPayment.count).to eq(1)
    expect(error(:post, "online-payments/#{online["id"]}/retry")).to include("already paid")
    expect(error(:post, "online-payments/#{online["id"]}/handled")).to include("how you solved it")
    data(:post, "online-payments/#{online["id"]}/handled", { reason: "Refunded, rfnd_9" })
    expect(PosAuditLog.last).to have_attributes(action: "resolve_payment", reason: "Refunded, rfnd_9", user: manager, amount: 10)
    expect(data(:get, "online-payments")).to be_empty
  end

  it "stops the link when the bill is paid another way, and takes the money when the link was paid first" do
    open_shift
    order = order_with
    stub_link
    online = start(order)
    cancel = stub_request(:post, "#{api}/payment_links/plink_1/cancel").to_return(json({ status: "cancelled" }))
    perform_enqueued_jobs { pay(order["id"], "10", method: "cash") }
    expect(cancel).to have_been_requested
    expect(PosOnlinePayment.sole).to be_cancelled

    order = order_with
    stub_link(id: "plink_2")
    online = start(order)
    stub_link(id: "plink_2", status: "paid")
    stub_request(:post, "#{api}/payment_links/plink_2/cancel").to_return(json({ error: { description: "already paid" } }, status: 400))
    expect(data(:delete, "online-payments/#{online["id"]}")).to include("status" => "paid")
  end

  it "stops the link of a bill that was merged into another, or paid off by taking a dish away" do
    open_shift
    merged = order_with
    stub_link
    start(merged)
    cancel = stub_request(:post, "#{api}/payment_links/plink_1/cancel").to_return(json({ status: "cancelled" }))
    target = order_with
    perform_enqueued_jobs { data(:post, "orders/#{target["id"]}/merge", { order_id: merged["id"] }) }
    expect(cancel).to have_been_requested
    expect(PosOnlinePayment.sole).to be_cancelled

    order = order_with(quantity: 2)
    pay(order["id"], "10", method: "cash")
    stub_link(id: "plink_2")
    start(order)
    cancel = stub_request(:post, "#{api}/payment_links/plink_2/cancel").to_return(json({ status: "cancelled" }))
    line = data(:get, "orders/#{order["id"]}")["lines"][0]
    perform_enqueued_jobs { data(:patch, "orders/#{order["id"]}/lines/#{line["id"]}", { quantity: 1 }) }
    expect(PosOrder.find_by(public_id: order["id"])).to be_paid
    expect(cancel).to have_been_requested
  end

  it "refuses the number of the online method, which Rails would take for its name" do
    open_shift
    order = order_with
    [ 4, "4", 0, nil ].each { |method| expect(error(:post, "orders/#{order["id"]}/payments", { payment_method: method, amount: 10, idempotency_key: "k" })).to be_present }
    expect(PosPayment.count).to eq(0)
  end

  it "never has two payment pages for one bill" do
    open_shift
    order = order_with
    record = PosOrder.sole
    # Another phone is asking the gateway at this moment.
    creating = PosOnlinePayment.create!(restaurant: restaurant, pos_order: record, amount: 10, expires_at: 20.minutes.from_now)
    expect(error(:post, "online-payments", { order_id: order["id"] })).to include("still open")
    expect(creating.reload).to be_pending
    expect { PosOnlinePayment.create!(creating.attributes.slice("restaurant_id", "pos_order_id", "amount", "expires_at")) }
      .to raise_error(ActiveRecord::RecordNotUnique)

    # That request died, so its row no longer counts.
    creating.update!(created_at: 2.minutes.ago)
    stub_link
    first = start(order)
    stub_request(:post, "#{api}/payment_links/plink_1/cancel").to_timeout
    expect(error(:post, "online-payments", { order_id: order["id"], amount: 5 })).to include("Could not reach")
    expect(PosOnlinePayment.pending.sole.public_id).to eq(first["id"])
  end

  it "makes no new page when the diner paid the old one a moment before" do
    open_shift
    order = order_with
    stub_link
    start(order)
    stub_link(status: "paid")
    stub_request(:post, "#{api}/payment_links/plink_1/cancel").to_return(json({ error: { description: "already paid" } }, status: 400))
    expect(error(:post, "online-payments", { order_id: order["id"], amount: 5 })).to include("already paid")
    expect(a_request(:post, "#{api}/payment_links/")).to have_been_made.once
    expect(PosOrder.sole).to be_paid
  end

  it "still finds money on a link that we stopped" do
    open_shift
    start(order_with.tap { stub_link })
    online = PosOnlinePayment.sole.tap(&:cancelled!)
    stub_link(status: "paid")
    Pos::OnlinePaymentService.new(restaurant).refresh(online)
    expect(online.reload).to be_paid
  end

  it "does not put another amount on the bill, also not when a manager tries again" do
    open_shift
    order = order_with
    stub_link(status: "paid", sen: 100)
    online = start(order)
    expect(check(online)["status"]).to eq("unapplied")
    expect(error(:post, "online-payments/#{online["id"]}/retry")).to include("another amount")
    expect(PosPayment.count).to eq(0)
  end

  it "keeps the payment that was really captured when a manager tries again" do
    open_shift
    order = order_with
    link = { id: "plink_1", short_url: "https://rzp.io/i/plink_1", status: "paid", amount_paid: 1000, currency: "MYR" }
    stub_link
    online = start(order)
    get_link = stub_request(:get, "#{api}/payment_links/plink_1")
    get_link.to_return(json({ **link, payments: [ { payment_id: "pay_failed", status: "failed", method: "fpx" } ] }))
    expect(check(online)["status"]).to eq("unapplied")
    get_link.to_return(json({ **link, payments: [ { payment_id: "pay_failed", status: "failed" }, { payment_id: "pay_ok", status: "captured", method: "card" } ] }))
    data(:post, "online-payments/#{online["id"]}/retry")
    expect(PosPayment.sole.reference).to eq("pay_ok")
    expect(PosOnlinePayment.sole).to have_attributes(gateway_payment_id: "pay_ok", gateway_method: "card")
  end

  it "looks for late money on stopped links once an hour, for three days" do
    open_shift
    start(order_with.tap { stub_link })
    online = PosOnlinePayment.sole.tap(&:cancelled!)
    asked = stub_link(status: "paid")
    Pos::SyncOnlinePaymentsJob.perform_now
    expect(online.reload).to be_cancelled
    travel(2.hours) { Pos::SyncOnlinePaymentsJob.perform_now }
    expect(online.reload).to be_paid

    online.update!(status: :expired)
    travel(4.days) { Pos::SyncOnlinePaymentsJob.perform_now }
    expect(online.reload).to be_expired
  end

  it "does not lose the money when the bill became free meanwhile" do
    open_shift
    order = order_with
    stub_link(status: "paid")
    online = start(order)
    data(:put, "orders/#{order["id"]}/discount", { discount_type: "percentage", discount_value: 100, reason: "Sorry" })
    expect(check(online)["status"]).to eq("unapplied")
    expect(data(:get, "online-payments").sole["id"]).to eq(online["id"])
    expect(PosOrder.sole).to be_open
  end

  describe "refunds" do
    let(:paid) do
      open_shift
      order = order_with
      stub_link(status: "paid")
      check(start(order))["order"]
    end
    let(:refund_url) { "#{api}/payments/pay_1/refund" }

    def ask(amount, key: SecureRandom.uuid)
      call(:post, "orders/#{paid["id"]}/refunds", { payment_id: paid["payments"][0]["id"], amount: amount, reason: "Cold", idempotency_key: key })
    end

    it "refunds through the gateway, and records nothing when the gateway refuses" do
      call = stub_request(:post, refund_url).to_return(json({ error: { description: "Your account does not have enough balance" } }, status: 400))
      expect(ask(4, key: "a").dig("errors", 0, "message")).to include("enough balance")
      expect(PosPayment.refunds.count).to eq(0)

      call.to_return(json({ id: "rfnd_1", status: "processed" }))
      expect(ask(4, key: "a")["data"]).to include("refunded_amount" => "4.0")
      ask(4, key: "a")
      attempt = PosOnlineRefund.last
      expect(attempt).to be_recorded
      expect(a_request(:post, refund_url).with(body: { amount: 400, receipt: attempt.public_id }, headers: { "X-Refund-Idempotency" => attempt.public_id }))
        .to have_been_made.once
      expect(PosPayment.refunds.sole).to have_attributes(amount: 4, reference: "rfnd_1")
    end

    it "refunds once when the answer is lost, whether staff try again or not" do
      stub_request(:post, refund_url).to_timeout
      expect(ask(4).dig("errors", 0, "message")).to include("may have gone through")
      expect(ask(5).dig("errors", 0, "message")).to include("still being checked")
      attempt = PosOnlineRefund.sole
      expect(attempt).to be_sent

      # Staff try again: the gateway gets the same key.
      ask(4)
      expect(PosOnlineRefund.count).to eq(1)
      expect(a_request(:post, refund_url).with(headers: { "X-Refund-Idempotency" => attempt.public_id })).to have_been_made.twice

      stub_request(:get, "#{api}/payments/pay_1/refunds?count=100").to_return(json({ items: [ { id: "rfnd_1", receipt: attempt.public_id } ] }))
      stub_request(:get, "#{api}/refunds/rfnd_1").to_return(json({ id: "rfnd_1", status: "processed" }))
      travel(2.minutes) { 2.times { Pos::SyncOnlineRefundsJob.perform_now } }
      expect(attempt.reload).to be_processed
      expect(PosPayment.refunds.sole.amount).to eq(4)
    end

    let(:refund_list) { "#{api}/payments/pay_1/refunds?count=100" }

    it "keeps the same key while the outcome is not known, also when the gateway says no to a later try" do
      stub_request(:post, refund_url).to_timeout
      ask(4)
      attempt = PosOnlineRefund.sole
      stub_request(:get, refund_list).to_return(json({ items: [] }))
      stub_request(:post, refund_url).to_return(json({ error: { description: "not enough balance" } }, status: 400))
      expect(ask(4).dig("errors", 0, "message")).to include("not enough balance", "earlier try may still have worked")
      travel(10.minutes) { Pos::SyncOnlineRefundsJob.perform_now }
      expect(attempt.reload).to be_sent

      stub_request(:post, refund_url).to_return(json({ id: "rfnd_1", status: "pending" }))
      stub_request(:get, "#{api}/refunds/rfnd_1").to_return(json({ id: "rfnd_1", status: "pending" }))
      travel(20.minutes) { Pos::SyncOnlineRefundsJob.perform_now }
      expect(attempt.reload).to be_recorded
      expect(a_request(:post, refund_url).with { |request| request.headers["X-Refund-Idempotency"] != attempt.public_id }).not_to have_been_made
      expect(PosPayment.refunds.sole.amount).to eq(4)
    end

    it "sends no money any more once staff may pay it back themselves" do
      stub_request(:post, refund_url).to_timeout
      ask(4)
      stub_request(:get, refund_list).to_return(json({ items: [] }))
      travel(61.minutes) do
        Pos::SyncOnlineRefundsJob.perform_now
        expect(ask(4).dig("errors", 0, "message")).to include("under Payments")
        expect(data(:get, "online-refunds")).to be_empty
      end
      travel(66.minutes) do
        waiting = data(:get, "online-refunds").sole
        data(:post, "online-refunds/#{waiting["id"]}/handled", { reason: "Paid", payment_method: "cash" })
        Pos::SyncOnlineRefundsJob.perform_now
      end
      expect(a_request(:post, refund_url)).to have_been_made.once
      expect(PosShift.sole.cash_in_drawer).to eq(96)
    end

    it "does not let staff pay a refund that the gateway has after all" do
      stub_request(:post, refund_url).to_timeout
      ask(4)
      id = PosOnlineRefund.sole.public_id
      stub_request(:get, refund_list).to_return(json({ items: [ { id: "rfnd_1", status: "processed", receipt: id } ] }))
      travel(2.hours) do
        expect(error(:post, "online-refunds/#{id}/handled", { reason: "Paid", payment_method: "cash" })).to include("Do not pay it again")
      end
      expect(PosPayment.refunds.sole).to have_attributes(payment_method: "online", reference: "rfnd_1")
      expect(PosOnlineRefund.sole).to be_recorded
    end

    it "believes a refund it finds over a no to the second request" do
      stub_request(:post, refund_url).to_timeout
      ask(10)
      stub_request(:post, refund_url).to_return(json({ error: { description: "The payment has been fully refunded already" } }, status: 400))
      stub_request(:get, "#{api}/payments/pay_1/refunds?count=100")
        .to_return(json({ items: [ { id: "rfnd_1", receipt: PosOnlineRefund.sole.public_id } ] }))
      expect(ask(10)["data"]).to include("refunded_amount" => "10.0")
    end

    it "lists a refund that failed while the answer was lost" do
      stub_request(:post, refund_url).to_timeout
      ask(4)
      failed = { id: "rfnd_1", status: "failed", receipt: PosOnlineRefund.sole.public_id }
      stub_request(:get, "#{api}/payments/pay_1/refunds?count=100").to_return(json({ items: [ failed ] }))
      # The list is enough. This one need not work.
      stub_request(:get, "#{api}/refunds/rfnd_1").to_timeout
      travel(2.minutes) { Pos::SyncOnlineRefundsJob.perform_now }
      expect(data(:get, "online-refunds").sole).to include("status" => "bounced", "gateway_refund_id" => "rfnd_1")
    end

    it "lists a refund that stays pending for weeks" do
      stub_request(:post, refund_url).to_return(json({ id: "rfnd_1", status: "pending" }))
      ask(4)
      expect(data(:get, "online-refunds")).to be_empty
      PosOnlineRefund.update_all(created_at: 15.days.ago)
      expect(data(:get, "online-refunds").sole["status"]).to eq("recorded")
    end

    it "pays parts back in cash without rounding each of them up" do
      stub_request(:post, refund_url).to_return(json({ id: "rfnd_1", status: "pending" }), json({ id: "rfnd_2", status: "pending" }))
      2.times { ask("0.53") }
      PosOnlineRefund.find_each(&:bounced!)
      data(:get, "online-refunds").each { |refund| data(:post, "online-refunds/#{refund["id"]}/handled", { reason: "Paid", payment_method: "cash" }) }
      expect(PosShift.sole.cash_in_drawer).to eq(BigDecimal("98.95"))
    end

    it "keeps what another process wrote when a late answer comes in" do
      stub_request(:post, refund_url).to_return(json({ id: "rfnd_1", status: "processed" }))
      ask(4)
      attempt = PosOnlineRefund.sole
      # This process read the refund before the answer was there.
      stale = PosOnlineRefund.find(attempt.id).tap { |copy| copy.status = :sent; copy.clear_changes_information }
      stub_request(:get, "#{api}/payments/pay_1/refunds?count=100").to_return(json({ items: [ { id: "rfnd_1", receipt: attempt.public_id } ] }))
      stub_request(:get, "#{api}/refunds/rfnd_1").to_return(json({ id: "rfnd_1", status: "processed" }))
      Pos::OnlineRefundService.new(restaurant).check(stale)
      expect(attempt.reload).to be_processed
      expect(PosPayment.refunds.count).to eq(1)
    end

    it "moves a failed refund to the drawer when staff pay it in cash" do
      stub_request(:post, refund_url).to_return(json({ id: "rfnd_1", status: "pending" }))
      ask("4.02")
      stub_request(:get, "#{api}/refunds/rfnd_1").to_return(json({ id: "rfnd_1", status: "failed" }))
      travel(1.hour) { Pos::SyncOnlineRefundsJob.perform_now }
      failed = data(:get, "online-refunds").sole
      expect(failed).to include("amount" => "4.02", "gateway_refund_id" => "rfnd_1")
      call(:get, "online-refunds", as_user: cashier)
      expect(response).to have_http_status(:forbidden)

      path = "online-refunds/#{failed["id"]}/handled"
      expect(error(:post, path, { payment_method: "cash" })).to include("how you solved it")
      expect(error(:post, path, { reason: "Paid" })).to include("how the customer got")
      expect(PosShift.sole.cash_in_drawer).to eq(100)
      data(:post, path, { reason: "Paid at the counter", payment_method: "cash" })
      expect(data(:get, "online-refunds")).to be_empty
      expect(PosPayment.refunds.sole).to have_attributes(payment_method: "cash", amount: BigDecimal("4.02"), rounding: BigDecimal("-0.02"))
      expect(PosShift.sole.cash_in_drawer).to eq(96)
      expect(error(:post, path, { reason: "Again", payment_method: "cash" })).to include("already done")
    end

    it "lets staff settle a refund that the gateway never confirms" do
      stub_request(:post, refund_url).to_timeout
      ask(4)
      expect(data(:get, "online-refunds")).to be_empty
      PosOnlineRefund.update_all(created_at: 2.hours.ago)
      # The keys do not work any more.
      stub_request(:get, refund_list).to_return(json({}, status: 401))
      waiting = data(:get, "online-refunds").sole
      expect(waiting["status"]).to eq("sent")
      data(:post, "online-refunds/#{waiting["id"]}/handled", { reason: "Dashboard shows it", payment_method: "online" })
      expect(PosPayment.refunds.sole).to have_attributes(payment_method: "online", amount: 4)
      expect(PosOnlineRefund.sole).to be_handled
    end
  end

  it "lets a diner pay the bill of their own table, which sends the order to the kitchen" do
    open_shift
    data(:post, "orders", { table_id: table.id })
    base = "/api/v2/public/pos/tables/#{table.qr_token}"
    headers = { "Accept" => "application/json", "Content-Type" => "application/json" }
    post "#{base}/orders", params: { batch: "b", lines: [ { item_id: item.id, quantity: 1 } ] }.to_json, headers: headers
    expect(response.parsed_body["data"]).to include("online_payment" => true)
    number = response.parsed_body.dig("data", "orders", 0, "number")

    stub_link(status: "paid")
    post "#{base}/payments", params: { order_number: number }.to_json, headers: headers
    online = response.parsed_body["data"]
    expect(online).to include("status" => "pending", "url" => "https://rzp.io/i/plink_1")
    get "#{base}/payments/#{online["id"]}", headers: headers
    order = PosOrder.sole
    expect(response.parsed_body["data"]).to include("status" => "paid", "receipt_id" => order.public_id)
    expect(order.pos_order_lines.sole).to be_sent

    other = create(:table, section: table.section)
    get "/api/v2/public/pos/tables/#{other.qr_token}/payments/#{online["id"]}", headers: headers
    expect(response).to have_http_status(:not_found)
  end
end
