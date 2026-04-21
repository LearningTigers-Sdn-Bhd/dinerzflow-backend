# frozen_string_literal: true

require 'rails_helper'

RSpec.describe VoucherBatch, type: :model do
  describe 'associations' do
    it { should belong_to(:restaurant) }
    it { should have_many(:voucher_batch_vouchers).dependent(:destroy) }
    it { should have_many(:vouchers).through(:voucher_batch_vouchers) }
    it { should have_many(:voucher_batch_customers).dependent(:destroy) }
    it { should have_many(:customers).through(:voucher_batch_customers) }
  end

  describe 'validations' do
    subject(:voucher_batch) { build(:voucher_batch) }

    it { should validate_uniqueness_of(:public_id) }
    it { should validate_inclusion_of(:scope).in_array(%w[all selective]) }

    it 'validates presence of public_id on update' do
      persisted_voucher_batch = create(:voucher_batch)
      persisted_voucher_batch.public_id = nil

      expect(persisted_voucher_batch).not_to be_valid
    end
  end

  describe 'callbacks' do
    it 'generates a public_id on create' do
      voucher_batch = create(:voucher_batch, public_id: nil)

      expect(voucher_batch.public_id).to match(/\ABCH_[A-Z0-9]{8}\z/)
    end
  end
end
