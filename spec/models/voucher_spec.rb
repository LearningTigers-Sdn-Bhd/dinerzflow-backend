# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Voucher, type: :model do
  describe 'associations' do
    it { should belong_to(:restaurant) }
    it { should have_one(:image).dependent(:destroy) }
  end

  describe 'validations' do
    it { should validate_presence_of(:name) }
    it { should validate_presence_of(:code) }
    it { should validate_presence_of(:voucher_type) }
    it { should validate_presence_of(:max_redemption) }
    it { should validate_numericality_of(:max_redemption).only_integer.is_greater_than_or_equal_to(1) }

    context 'uniqueness' do
      subject { build(:voucher) }
      it { should validate_uniqueness_of(:code).scoped_to(:restaurant_id).case_insensitive }

      it 'validates presence of public_id on update' do
        voucher = create(:voucher)
        voucher.public_id = nil
        expect(voucher).not_to be_valid
      end
    end

    context 'when percentage or fixed' do
      it 'validates value is numerical' do
        voucher = build(:voucher, voucher_type: :percentage, value: -1)
        expect(voucher).not_to be_valid
        voucher.value = 10
        expect(voucher).to be_valid
      end
    end
  end

  describe 'enums' do
    it { should define_enum_for(:voucher_type).with_values(percentage: 0, fixed: 1, free_items: 2) }
  end

  describe 'scopes' do
    let!(:active_voucher) { create(:voucher, active_status: true) }
    let!(:inactive_voucher) { create(:voucher, active_status: false) }
    let!(:archived_voucher) { create(:voucher, :archived) }

    it 'filters active vouchers' do
      expect(Voucher.active).to include(active_voucher)
      expect(Voucher.active).not_to include(inactive_voucher)
      expect(Voucher.active).not_to include(archived_voucher)
    end

    it 'filters archived vouchers' do
      expect(Voucher.discarded).to include(archived_voucher)
      expect(Voucher.discarded).not_to include(active_voucher)
    end
  end
end
