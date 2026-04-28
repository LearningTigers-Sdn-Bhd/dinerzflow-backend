# frozen_string_literal: true

require "rails_helper"

RSpec.describe PosIntegrations::LoyverseClientService do
  let(:access_token) { "test_token" }
  let(:service) { described_class.new(access_token) }
  let(:base_url) { "https://api.loyverse.com/v1.0" }

  describe "#ping" do
    it "returns true when the API call is successful" do
      stub_request(:get, "#{base_url}/stores")
        .with(headers: { "Authorization" => "Bearer #{access_token}" })
        .to_return(status: 200, body: { "stores" => [] }.to_json, headers: { "Content-Type" => "application/json" })

      expect(service.ping).to be true
    end

    it "returns false when the API call fails" do
      stub_request(:get, "#{base_url}/stores")
        .to_return(status: 401)

      expect(service.ping).to be false
    end

    it "logs and returns false when a Faraday error occurs" do
      stub_request(:get, "#{base_url}/stores").to_raise(Faraday::ConnectionFailed.new("Connection failed"))

      expect(Rails.logger).to receive(:error).with(/Loyverse API Connection Error/)
      expect(service.ping).to be false
    end
  end
end
