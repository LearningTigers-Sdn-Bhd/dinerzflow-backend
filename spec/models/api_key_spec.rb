# frozen_string_literal: true

require "rails_helper"

RSpec.describe ApiKey, type: :model do
  let(:user) { create(:user) }

  describe "generation" do
    it "generates a token on create" do
      api_key = ApiKey.create(user: user, name: "Test Key")
      expect(api_key.token_encrypted).to be_present
      expect(api_key.token_digest).to be_present
      expect(api_key.key_prefix).to start_with("df_sk_live_")
      expect(api_key.raw_token).to be_present
    end
  end

  describe "encryption" do
    it "encrypts the token in the database" do
      api_key = ApiKey.create(user: user, name: "Test Key")
      raw_token = api_key.raw_token
      
      # Reload from DB to ensure it's encrypted
      db_record = ApiKey.find(api_key.id)
      expect(db_record.token_encrypted).to eq(raw_token)
      
      # Verify it's encrypted in the database column
      # We check the raw column value directly
      raw_value = ApiKey.connection.select_value("SELECT token_encrypted FROM api_keys WHERE id = #{api_key.id}")
      expect(raw_value).not_to eq(raw_token)
    end
  end

  describe ".authenticate" do
    it "finds the correct key for a valid token" do
      api_key = ApiKey.create(user: user, name: "Test Key")
      found_key = ApiKey.authenticate(api_key.raw_token)
      expect(found_key).to eq(api_key)
    end

    it "returns nil for an invalid token" do
      expect(ApiKey.authenticate("invalid_token")).to be_nil
    end
  end

  describe "#expired?" do
    it "is false if expired_at is nil" do
      api_key = ApiKey.create(user: user, name: "Test Key")
      expect(api_key.expired?).to be false
    end

    it "is false if expired_at is in the future" do
      api_key = ApiKey.create(user: user, name: "Test Key", expired_at: 1.day.from_now)
      expect(api_key.expired?).to be false
    end

    it "is true if expired_at is in the past" do
      api_key = ApiKey.create(user: user, name: "Test Key")
      # Manually update to bypass validation if necessary
      api_key.update_columns(expired_at: 1.day.ago)
      expect(api_key.expired?).to be true
    end
  end
end
