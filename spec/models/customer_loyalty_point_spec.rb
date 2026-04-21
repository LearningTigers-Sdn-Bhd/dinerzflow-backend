# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CustomerLoyaltyPoint, type: :model do
  describe 'associations' do
    it { should belong_to(:customer) }
  end

  describe 'validations' do
    it { should validate_numericality_of(:current_points).is_greater_than_or_equal_to(0).only_integer }
    it { should validate_numericality_of(:lifetime_earned_points).is_greater_than_or_equal_to(0).only_integer }
    it { should validate_numericality_of(:lifetime_redeemed_points).is_greater_than_or_equal_to(0).only_integer }
    it { should validate_numericality_of(:lifetime_expired_points).is_greater_than_or_equal_to(0).only_integer }
  end
end
