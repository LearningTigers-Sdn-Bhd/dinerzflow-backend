# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CustomerVoucher, type: :model do
  describe 'associations' do
    it { should belong_to(:customer) }
    it { should belong_to(:voucher) }
  end

  describe 'validations' do
    subject { create(:customer_voucher) }
    it { should validate_uniqueness_of(:customer_id).scoped_to(:voucher_id).with_message("has already received this voucher") }
    
    it 'validates presence of public_id on update' do
      cv = create(:customer_voucher)
      cv.public_id = nil
      expect(cv).not_to be_valid
    end

    it 'validates redeem_count cannot exceed voucher max_redemption' do
      voucher = create(:voucher, max_redemption: 1)
      cv = create(:customer_voucher, voucher: voucher, redeem_count: 1)
      expect(cv).to be_valid
      
      cv.redeem_count = 2
      expect(cv).not_to be_valid
      expect(cv.errors[:redeem_count]).to include("cannot exceed voucher maximum redemptions")
    end
  end

  describe 'methods' do
    let(:voucher) { create(:voucher, max_redemption: 2) }
    let(:cv) { create(:customer_voucher, voucher: voucher, redeem_count: 1) }

    describe '#available_redemptions' do
      it 'returns correct remaining redemptions' do
        expect(cv.available_redemptions).to eq(1)
      end
    end

    describe '#can_redeem?' do
      it 'returns true if under limit' do
        expect(cv.can_redeem?).to be true
      end

      it 'returns false if at limit' do
        cv.redeem_count = 2
        expect(cv.can_redeem?).to be false
      end
    end
  end
end
