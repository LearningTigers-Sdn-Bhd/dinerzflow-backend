# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Vouchers::RedemptionService, type: :service do
  let(:restaurant) { create(:restaurant) }
  let(:other_restaurant) { create(:restaurant) }
  let!(:voucher) { create(:voucher, restaurant: restaurant, code: 'WELCOME10', active_status: true, max_redemption: 1) }
  let!(:customer) { create(:customer, restaurant: restaurant) }
  let!(:cv) { create(:customer_voucher, customer: customer, voucher: voucher, code: 'TEST1234') }
  let!(:other_voucher) { create(:voucher, restaurant: other_restaurant, code: 'OTHER10', active_status: true, max_redemption: 1) }
  let!(:other_customer) { create(:customer, restaurant: other_restaurant) }
  let!(:other_cv) { create(:customer_voucher, customer: other_customer, voucher: other_voucher, code: 'OTHR1234') }

  subject { described_class.new(restaurant_id: restaurant.id) }

  describe '#verify' do
    it 'returns voucher data by public_id' do
      result = subject.verify(identifier: cv.public_id)
      expect(result[:success]).to be true
      expect(result[:data][:public_id]).to eq(cv.public_id)
      expect(result[:data][:code]).to eq(cv.code)
    end

    it 'returns voucher data by code' do
      result = subject.verify(identifier: cv.code)
      expect(result[:success]).to be true
      expect(result[:data][:public_id]).to eq(cv.public_id)
    end

    it 'returns voucher data by code with hyphens' do
      result = subject.verify(identifier: 'TEST-1234')
      expect(result[:success]).to be true
      expect(result[:data][:public_id]).to eq(cv.public_id)
    end

    it 'returns success false if voucher not found' do
      result = subject.verify(identifier: 'invalid')
      expect(result[:success]).to be false
      expect(result[:message]).to eq("Voucher not found.")
    end

    it 'includes restaurant metadata in payload' do
      result = subject.verify(identifier: cv.public_id)
      expect(result[:success]).to be true
      expect(result[:data][:restaurant][:public_id]).to eq(restaurant.public_id)
      expect(result[:data][:restaurant][:name]).to eq(restaurant.name)
    end

    it 'returns success false if maximum redemptions reached' do
      create(:customer_voucher_redemption, customer_voucher: cv)
      result = subject.verify(identifier: cv.public_id)
      expect(result[:success]).to be false
      expect(result[:message]).to eq("Maximum redemptions reached.")
    end
  end

  describe '#redeem' do
    context 'when redemption is valid' do
      it 'creates a redemption record by public_id' do
        initial = Customers::LoyaltyPointsService::ACCOUNT_CREATED_POINTS
        expect {
          result = subject.redeem(identifier: cv.public_id, final_amount: 100)
          expect(result[:success]).to be true
        }.to change(CustomerVoucherRedemption, :count).by(1)
          .and change(CustomerLoyaltyPointTransaction, :count).by(1)

        expect(customer.reload.customer_loyalty_point.current_points).to eq(initial + 100)
        expect(customer.customer_loyalty_point_transactions.last.metadata).to include('event' => 'voucher_redeemed')
      end

      it 'creates a redemption record by code' do
        initial = Customers::LoyaltyPointsService::ACCOUNT_CREATED_POINTS
        expect {
          result = subject.redeem(identifier: cv.code, final_amount: 50)
          expect(result[:success]).to be true
        }.to change(CustomerVoucherRedemption, :count).by(1)
          .and change(CustomerLoyaltyPointTransaction, :count).by(1)

        expect(customer.reload.customer_loyalty_point.current_points).to eq(initial + 50)
      end
    end

    context 'when maximum redemptions reached' do
      before do
        create(:customer_voucher_redemption, customer_voucher: cv)
      end

      it 'fails to redeem' do
        result = subject.redeem(identifier: cv.public_id)
        expect(result[:success]).to be false
        expect(result[:message]).to eq("Maximum redemptions reached.")
        expect(customer.customer_loyalty_point_transactions.pluck(:metadata)).not_to include(include('event' => 'voucher_redeemed'))
      end
    end
  end

  describe 'authorized_restaurant_ids scope' do
    subject(:global_subject) { described_class.new(authorized_restaurant_ids: [ restaurant.id ]) }

    it 'allows vouchers from authorized restaurants' do
      result = global_subject.verify(identifier: cv.public_id)
      expect(result[:success]).to be true
    end

    it 'hides vouchers from unauthorized restaurants' do
      result = global_subject.verify(identifier: other_cv.public_id)
      expect(result[:success]).to be false
      expect(result[:message]).to eq('Voucher not found.')
    end
  end
end
