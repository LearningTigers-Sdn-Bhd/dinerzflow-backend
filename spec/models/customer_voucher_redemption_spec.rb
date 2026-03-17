# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CustomerVoucherRedemption, type: :model do
  describe 'associations' do
    it { should belong_to(:customer_voucher) }
    it { should belong_to(:redeemer).class_name('User').optional }
  end

  describe 'callbacks' do
    it 'sets redeemed_at on create' do
      redemption = create(:customer_voucher_redemption, redeemed_at: nil)
      expect(redemption.redeemed_at).to be_present
    end
  end
end
