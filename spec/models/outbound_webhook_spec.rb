# frozen_string_literal: true

require "rails_helper"

RSpec.describe OutboundWebhook, type: :model do
  describe "associations" do
    it { is_expected.to belong_to(:restaurant) }
  end

  describe "enums" do
    it { is_expected.to define_enum_for(:feature).with_values(customer: 0, voucher: 1, table_reservation: 2) }
  end

  describe "validations" do
    subject { build(:outbound_webhook) }

    it { is_expected.to validate_presence_of(:webhook_url) }
    it { is_expected.to validate_presence_of(:feature) }

    it "validates webhook_url format" do
      subject.webhook_url = "invalid-url"
      expect(subject).to be_invalid
      subject.webhook_url = "https://example.com"
      expect(subject).to be_valid
    end

    it "validates uniqueness of feature scoped to restaurant_id" do
      restaurant = create(:restaurant)
      create(:outbound_webhook, restaurant: restaurant, feature: :customer)
      duplicate = build(:outbound_webhook, restaurant: restaurant, feature: :customer)
      expect(duplicate).to be_invalid
    end
  end
end
