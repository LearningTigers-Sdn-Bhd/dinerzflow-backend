# frozen_string_literal: true

require "rails_helper"

RSpec.describe Vouchers::ImageWarmerJob, type: :job do
  let(:public_id) { "test-voucher-123" }
  let(:frontend_url) { "https://app.dinerzflow.com" }

  before do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("FRONTEND_URL").and_return(frontend_url)
  end

  it "performs a GET request to the correct frontend URL" do
    expected_url = "#{frontend_url}/api/image/vouchers/#{public_id}"
    stub_request(:get, expected_url).to_return(status: 200)

    described_class.perform_now(public_id)

    expect(a_request(:get, expected_url)).to have_been_made.once
  end

  it "handles missing FRONTEND_URL gracefully" do
    allow(ENV).to receive(:[]).with("FRONTEND_URL").and_return(nil)
    
    expect(Net::HTTP).not_to receive(:get_response)
    
    described_class.perform_now(public_id)
  end

  it "logs a warning but does not crash on network error" do
    stub_request(:get, /.*/).to_raise(StandardError.new("Network failure"))
    
    expect(Rails.logger).to receive(:warn).with(/Failed to warm cache/)
    
    expect {
      described_class.perform_now(public_id)
    }.not_to raise_error
  end
end
