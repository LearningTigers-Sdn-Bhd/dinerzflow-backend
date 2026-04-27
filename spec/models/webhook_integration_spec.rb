# frozen_string_literal: true

require "rails_helper"

RSpec.describe WebhookIntegration, type: :model do
  describe "associations" do
    it "belongs to restaurant" do
      association = described_class.reflect_on_association(:restaurant)

      expect(association&.macro).to eq(:belongs_to)
    end
  end

  describe "enums" do
    it "defines the expected feature values" do
      expect(described_class.features).to eq(
        "customer" => 0,
        "voucher" => 1,
        "table_reservation" => 2
      )
    end
  end

  describe "validations" do
    subject { build(:webhook_integration) }

    it "validates webhook_url presence" do
      subject.webhook_url = nil

      expect(subject).to be_invalid
      expect(subject.errors[:webhook_url]).to be_present
    end

    it "validates feature presence" do
      subject.feature = nil

      expect(subject).to be_invalid
      expect(subject.errors[:feature]).to be_present
    end

    it "validates webhook_url format" do
      subject.webhook_url = "invalid-url"
      expect(subject).to be_invalid
      subject.webhook_url = "https://example.com"
      expect(subject).to be_valid
    end

    it "validates uniqueness of feature scoped to restaurant_id" do
      restaurant = create(:restaurant)
      create(:webhook_integration, restaurant: restaurant, feature: :customer)
      duplicate = build(:webhook_integration, restaurant: restaurant, feature: :customer)
      expect(duplicate).to be_invalid
    end
  end
end
