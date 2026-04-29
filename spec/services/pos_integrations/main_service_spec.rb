# frozen_string_literal: true

require "rails_helper"

RSpec.describe PosIntegrations::MainService do
  let(:restaurant) { create(:restaurant) }
  let(:restaurant_feature) { create(:restaurant_feature, restaurant: restaurant, feature: :pos_system_integration, config: config) }
  let(:service) { described_class.new(restaurant_feature) }

  describe "#ping" do
    context "when brand is loyverse" do
      let(:config) { { "brand_name" => "loyverse", "access_token" => "valid_token" } }

      it "delegates ping to LoyverseClientService" do
        client_instance = instance_double(PosIntegrations::LoyverseClientService)
        expect(PosIntegrations::LoyverseClientService).to receive(:new).with("valid_token").and_return(client_instance)
        expect(client_instance).to receive(:ping).and_return(true)

        expect(service.ping).to be true
      end

      context "when access_token is missing" do
        let(:config) { { "brand_name" => "loyverse" } }

        it "returns false" do
          expect(service.ping).to be false
        end
      end
    end

    context "when brand is unsupported" do
      let(:config) { { "brand_name" => "unknown_pos" } }

      it "returns false" do
        expect(service.ping).to be false
      end
    end
  end

  describe "#subscribe_webhook" do
    let(:config) { { "brand_name" => "loyverse", "access_token" => "valid_token" } }

    it "subscribes via client and updates nested config" do
      client_instance = instance_double(PosIntegrations::LoyverseClientService)
      allow(PosIntegrations::LoyverseClientService).to receive(:new).and_return(client_instance)
      expect(client_instance).to receive(:subscribe_webhook).with(anything, "customers.update").and_return({ "id" => "webhook_123" })

      service.subscribe_webhook("customer_sync")

      updated_config = restaurant_feature.reload.config
      expect(updated_config["webhooks"]["features"]["customer_sync"]).to include(
        "enabled" => true,
        "webhook_id" => "webhook_123",
        "event_type" => "customers.update"
      )
    end
  end

  describe "#unsubscribe_webhook" do
    let(:config) do
      {
        "brand_name" => "loyverse",
        "access_token" => "valid_token",
        "webhooks" => {
          "features" => {
            "customer_sync" => { "webhook_id" => "webhook_123" }
          }
        }
      }
    end

    it "unsubscribes via client and explicitly disables in config" do
      client_instance = instance_double(PosIntegrations::LoyverseClientService)
      allow(PosIntegrations::LoyverseClientService).to receive(:new).and_return(client_instance)
      expect(client_instance).to receive(:unsubscribe_webhook).with("webhook_123")

      service.unsubscribe_webhook("customer_sync")

      updated_config = restaurant_feature.reload.config
      expect(updated_config["webhooks"]["features"]["customer_sync"]).to include(
        "enabled" => false,
        "webhook_id" => nil
      )
    end
  end
end
