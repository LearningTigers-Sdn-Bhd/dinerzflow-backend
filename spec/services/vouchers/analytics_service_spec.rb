# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Vouchers::AnalyticsService, type: :service do
  let(:restaurant) { create(:restaurant) }
  let(:other_restaurant) { create(:restaurant) }

  let!(:voucher) { create(:voucher, restaurant: restaurant, active_status: true) }
  let!(:other_voucher) { create(:voucher, restaurant: other_restaurant, active_status: true) }

  let!(:customer) { create(:customer, restaurant: restaurant) }
  let!(:other_customer) { create(:customer, restaurant: other_restaurant) }

  let!(:customer_voucher) { create(:customer_voucher, customer: customer, voucher: voucher) }
  let!(:other_customer_voucher) { create(:customer_voucher, customer: other_customer, voucher: other_voucher) }

  before do
    create(:customer_voucher_redemption, customer_voucher: customer_voucher, redeemed_at: Time.current)
    create(:customer_voucher_redemption, customer_voucher: other_customer_voucher, redeemed_at: Time.current)
  end

  it 'supports scoped vouchers relation for universal analytics' do
    result = described_class.new(vouchers_scope: Voucher.where(restaurant_id: restaurant.id)).call

    expect(result[:summary][:total_vouchers]).to eq(1)
    expect(result[:summary][:total_distributed]).to eq(1)
    expect(result[:summary][:total_redeemed]).to eq(1)
  end

  it 'keeps period fallback semantics for invalid period' do
    result = described_class.new(vouchers_scope: Voucher.where(restaurant_id: restaurant.id), period: 123).call

    expect(result[:redemption_trends].size).to eq(7)
  end
end
