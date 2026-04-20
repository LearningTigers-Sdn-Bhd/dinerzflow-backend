# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CustomerLoyaltyPointTransaction, type: :model do
  describe 'associations' do
    it { should belong_to(:customer) }
    it { should belong_to(:source).optional }
  end

  describe 'validations' do
    it { should validate_numericality_of(:points).is_greater_than(0).only_integer }

    it 'requires a valid transaction_type' do
      transaction = build(:customer_loyalty_point_transaction, transaction_type: 'invalid')

      expect(transaction).not_to be_valid
      expect(transaction.errors[:transaction_type]).to include('is not included in the list')
    end

    it 'generates a randomized reference_id on create' do
      transaction = create(:customer_loyalty_point_transaction)

      expect(transaction.reference_id).to match(/\Aref-[A-Z0-9]{10}\z/)
    end
  end
end
