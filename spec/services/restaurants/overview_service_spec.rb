# frozen_string_literal: true

require "rails_helper"

RSpec.describe Restaurants::OverviewService do
  let(:restaurant) { create(:restaurant) }
  let(:service) { described_class.new(restaurant) }

  describe "#call" do
    let(:customer) { create(:customer, restaurant: restaurant) }
    let!(:voucher) { create(:voucher, restaurant: restaurant, active_status: true) }
    let!(:customer_log) { create(:customer_log, customer: customer, action_name: "test_action", created_at: Time.current) }
    let!(:customer_voucher) { create(:customer_voucher, customer: customer, voucher: voucher) }
    let!(:redemption) { create(:customer_voucher_redemption, customer_voucher: customer_voucher, redeemed_at: 1.hour.ago) }

    context "when table_reservation feature is disabled" do
      it "returns metrics without bookings" do
        # customer is created here due to let! or first usage
        create(:customer, restaurant: restaurant)
        result = service.call
        expect(result[:metrics][:bookings]).to be_nil
        expect(result[:metrics][:active_vouchers]).to eq(1)
        expect(result[:metrics][:new_customers]).to eq(2) # 1 from let + 1 here
      end
    end

    context "when table_reservation feature is enabled" do
      before do
        create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation)
        # Explicitly set to today (default is tomorrow in factory)
        create(:reservation, customer: customer, start_time: Time.current, end_time: Time.current + 1.hour)
      end

      it "returns metrics with bookings" do
        result = service.call
        expect(result[:metrics][:bookings]).to eq(1)
      end
    end

    it "returns combined recent activity sorted by timestamp" do
      # customer (created today) already exists from the let block
      result = service.call
      expect(result[:metrics][:new_customers]).to eq(1)

      activity = result[:recent_activity]
      expect(activity.size).to eq(3)
      expect(activity.first[:timestamp]).to be > activity.last[:timestamp]
      expect(activity.map { |a| a[:type] }).to contain_exactly("customer_log", "voucher_redemption", "customer_log")
    end
  end
end
