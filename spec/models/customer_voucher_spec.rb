# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CustomerVoucher, type: :model do
  describe 'associations' do
    it { should belong_to(:customer) }
    it { should belong_to(:voucher) }
    it { should have_many(:redemptions).class_name('CustomerVoucherRedemption').dependent(:destroy) }
  end

  describe 'validations' do
    subject { create(:customer_voucher) }
    it { should validate_uniqueness_of(:customer_id).scoped_to(:voucher_id).with_message('has already received this voucher') }

    it 'validates presence of public_id on update' do
      cv = create(:customer_voucher)
      cv.public_id = nil
      expect(cv).not_to be_valid
    end

    it 'validates redemptions cannot exceed voucher max_redemption' do
      voucher = create(:voucher, max_redemption: 1)
      cv = create(:customer_voucher, voucher: voucher)
      create(:customer_voucher_redemption, customer_voucher: cv)
      
      # Now try to add another redemption
      new_redemption = build(:customer_voucher_redemption, customer_voucher: cv)
      expect(new_redemption.valid?).to be false
      expect(new_redemption.errors[:base]).to include("Maximum redemptions reached for this voucher.")
    end
  end

  describe 'methods' do
    let(:voucher) { create(:voucher, max_redemption: 3) }
    let(:cv) { create(:customer_voucher, voucher: voucher) }

    describe '#redeem_count' do
      it 'returns the number of redemptions' do
        expect(cv.redeem_count).to eq(0)
        create(:customer_voucher_redemption, customer_voucher: cv)
        expect(cv.redeem_count).to eq(1)
      end
    end

    describe '#available_redemptions' do
      it 'returns correct remaining redemptions' do
        expect(cv.available_redemptions).to eq(3)
        create(:customer_voucher_redemption, customer_voucher: cv)
        expect(cv.available_redemptions).to eq(2)
      end
    end

    describe '#can_redeem?' do
      it 'returns true if under limit' do
        create(:customer_voucher_redemption, customer_voucher: cv)
        expect(cv.can_redeem?).to be true
      end

      it 'returns false if at limit' do
        voucher.update(max_redemption: 1)
        create(:customer_voucher_redemption, customer_voucher: cv)
        expect(cv.can_redeem?).to be false
      end
    end
  end
end
