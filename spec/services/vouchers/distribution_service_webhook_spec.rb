# frozen_string_literal: true

require "rails_helper"

RSpec.describe Vouchers::DistributionService do
  let(:restaurant) { create(:restaurant) }
  let(:service) { described_class.new(restaurant_id: restaurant.id) }
  let(:voucher) { create(:voucher, restaurant: restaurant) }
  let(:customer) { create(:customer, restaurant: restaurant, name: "John Doe", phone: "123456789") }
  let(:webhook_url) { "https://example.com/voucher-webhook" }

  before do
    # Ensure active job is in test mode
    ActiveJob::Base.queue_adapter = :test
  end

  context "with webhook configured" do
    before do
      create(:outbound_webhook, restaurant: restaurant, feature: :voucher, webhook_url: webhook_url)
    end

    describe "#distribute_all_to_all_customers" do
      it "enqueues the DispatchJob with correct data" do
        customer # ensure created
        voucher # ensure created

        expect {
          service.distribute_all_to_all_customers
        }.to have_enqueued_job(Webhooks::DispatchJob).with(
          webhook_url,
          "send_voucher",
          hash_including(
            batch_id: be_a(String),
            receivers: [ { name: "John Doe", phone: "123456789" } ],
            event_message: "festives"
          )
        )
      end
    end

    describe "#distribute_to_all_customers" do
      it "enqueues the DispatchJob" do
        customer # ensure created

        expect {
          service.distribute_to_all_customers(voucher_code: voucher.code)
        }.to have_enqueued_job(Webhooks::DispatchJob).with(
          webhook_url,
          "send_voucher",
          hash_including(
            batch_id: be_a(String),
            receivers: [ { name: "John Doe", phone: "123456789" } ],
            event_message: "festives"
          )
        )
      end
    end

    describe "#distribute_to_selected_customers" do
      it "enqueues the DispatchJob" do
        expect {
          service.distribute_to_selected_customers(
            voucher_public_ids: [ voucher.public_id ],
            customer_public_ids: [ customer.public_id ]
          )
        }.to have_enqueued_job(Webhooks::DispatchJob).with(
          webhook_url,
          "send_voucher",
          hash_including(
            batch_id: be_a(String),
            receivers: [ { name: "John Doe", phone: "123456789" } ],
            event_message: "festives"
          )
        )
      end

      it "enqueues the ImageWarmerJob for each distributed voucher" do
        expect {
          service.distribute_to_selected_customers(
            voucher_public_ids: [ voucher.public_id ],
            customer_public_ids: [ customer.public_id ]
          )
        }.to have_enqueued_job(::Vouchers::ImageWarmerJob).at_least(:once)
      end
    end
  end

  describe "ImageWarmerJob triggering" do
    it "enqueues ImageWarmerJob in #distribute_to_customer" do
      expect {
        service.distribute_to_customer(phone: "999888777", voucher_code: voucher.code)
      }.to have_enqueued_job(::Vouchers::ImageWarmerJob).once
    end

    it "enqueues ImageWarmerJob in #distribute_to_customer even if already assigned" do
      create(:customer_voucher, customer: customer, voucher: voucher)
      expect {
        service.distribute_to_customer(phone: customer.phone, voucher_code: voucher.code)
      }.to have_enqueued_job(::Vouchers::ImageWarmerJob).once
    end

    it "enqueues ImageWarmerJob in #bulk_distribute_to_customer" do
      voucher2 = create(:voucher, restaurant: restaurant)
      expect {
        service.bulk_distribute_to_customer(
          phone: "999888777",
          voucher_codes: [ voucher.code, voucher2.code ]
        )
      }.to have_enqueued_job(::Vouchers::ImageWarmerJob).twice
    end
  end

  context "without webhook configured" do
    it "does not enqueue the job" do
      expect {
        service.distribute_all_to_all_customers
      }.not_to have_enqueued_job(Webhooks::DispatchJob)
    end
  end
end
