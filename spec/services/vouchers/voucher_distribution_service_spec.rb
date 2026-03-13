# frozen_string_literal: true

require 'rails_helper'

RSpec.describe VoucherDistributionService, type: :service do
  let(:restaurant) { create(:restaurant) }
  let!(:voucher) { create(:voucher, restaurant: restaurant, code: 'WELCOME10', active_status: true) }
  let(:phone) { '1234567890' }

  subject { described_class.new(restaurant_id: restaurant.id) }

  describe '#distribute_one' do
    context 'when voucher exists and is active' do
      it 'assigns the voucher to the customer' do
        result = subject.distribute_one(phone: phone, voucher_code: voucher.code)
        expect(result[:success]).to be true
        expect(result[:message]).to match(/assigned to #{phone}/)
        
        customer = Customer.find_by(phone: phone)
        expect(customer.vouchers).to include(voucher)
      end

      it 'fails if customer already has the voucher' do
        subject.distribute_one(phone: phone, voucher_code: voucher.code)
        result = subject.distribute_one(phone: phone, voucher_code: voucher.code)
        
        expect(result[:success]).to be false
        expect(result[:message]).to match(/has already received this voucher/)
      end
    end

    context 'when voucher is inactive' do
      before { voucher.update(active_status: false) }
      
      it 'fails to distribute' do
        result = subject.distribute_one(phone: phone, voucher_code: voucher.code)
        expect(result[:success]).to be false
        expect(result[:message]).to match(/not found or inactive/)
      end
    end
  end

  describe '#distribute_all' do
    let!(:voucher2) { create(:voucher, restaurant: restaurant, code: 'GIFT5', active_status: true) }
    let!(:inactive_voucher) { create(:voucher, restaurant: restaurant, active_status: false) }

    it 'assigns all active vouchers to the customer' do
      result = subject.distribute_all(phone: phone)
      expect(result[:success]).to be true
      expect(result[:results][:success]).to contain_exactly(voucher.code, voucher2.code)
      
      customer = Customer.find_by(phone: phone)
      expect(customer.vouchers.count).to eq(2)
    end

    it 'skips vouchers already assigned' do
      create(:customer_voucher, customer: create(:customer, restaurant: restaurant, phone: phone), voucher: voucher)
      
      result = subject.distribute_all(phone: phone)
      expect(result[:results][:success]).to contain_exactly(voucher2.code)
      expect(result[:results][:skipped]).to contain_exactly(voucher.code)
    end
  end

  describe '#redeem' do
    let(:customer) { create(:customer, restaurant: restaurant, phone: phone) }
    let(:cv) { create(:customer_voucher, customer: customer, voucher: voucher) }

    context 'when redemption is valid' do
      it 'increments redeem_count' do
        result = subject.redeem(public_id: cv.public_id)
        expect(result[:success]).to be true
        expect(cv.reload.redeem_count).to eq(1)
        expect(cv.redeemed_at).not_to be_nil
      end
    end

    context 'when maximum redemptions reached' do
      before do
        voucher.update(max_redemption: 1)
        cv.update(redeem_count: 1)
      end

      it 'fails to redeem' do
        result = subject.redeem(public_id: cv.public_id)
        expect(result[:success]).to be false
        expect(result[:message]).to match(/Maximum redemptions reached/)
      end
    end

    context 'when voucher is archived' do
      before { voucher.discard! }

      it 'fails to redeem' do
        result = subject.redeem(public_id: cv.public_id)
        expect(result[:success]).to be false
        expect(result[:message]).to match(/expired or inactive/)
      end
    end
  end
end
