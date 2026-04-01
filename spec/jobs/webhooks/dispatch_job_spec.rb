# frozen_string_literal: true

require "rails_helper"

RSpec.describe Webhooks::DispatchJob, type: :job do
  describe "#perform" do
    let(:webhook_url) { "https://example.com/webhook" }
    let(:action) { "send_voucher" }
    let(:data) { { receiver_phones: [ "123456" ], voucher_public_ids: [ "v-123" ] } }

    it "sends a POST request to the webhook URL" do
      stub_request(:post, webhook_url)
        .with(
          body: hash_including(
            "action" => action,
            "data" => hash_including("receiver_phones" => [ "123456" ], "voucher_public_ids" => [ "v-123" ]),
            "timestamp" => be_a(String)
          ),
          headers: { "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: "", headers: {})

      described_class.perform_now(webhook_url, action, data)

      expect(WebMock).to have_requested(:post, webhook_url).once
    end

    it "re-enqueues the job if the request fails" do
      stub_request(:post, webhook_url).to_return(status: 500)

      expect {
        described_class.perform_now(webhook_url, action, data)
      }.to enqueue_job(described_class).with(webhook_url, action, data)
    end
  end
end
