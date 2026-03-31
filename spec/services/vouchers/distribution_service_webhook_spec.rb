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
            receivers: [{ name: "John Doe", phone: "123456789" }],
            voucher_public_ids: [voucher.public_id],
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
            receivers: [{ name: "John Doe", phone: "123456789" }],
            voucher_public_ids: [voucher.public_id],
            event_message: "festives"
          )
        )
      end
    end

    describe "#distribute_to_selected_customers" do
      it "enqueues the DispatchJob" do
        expect {
          service.distribute_to_selected_customers(
            voucher_public_ids: [voucher.public_id],
            customer_public_ids: [customer.public_id]
          )
        }.to have_enqueued_job(Webhooks::DispatchJob).with(
          webhook_url,
          "send_voucher",
          hash_including(
            receivers: [{ name: "John Doe", phone: "123456789" }],
            voucher_public_ids: [voucher.public_id],
            event_message: "festives"
          )
        )
      end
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
