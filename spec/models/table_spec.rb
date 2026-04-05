# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Table, type: :model do
  describe 'associations' do
    it { should belong_to(:section) }
    it { should have_many(:reservation_tables).dependent(:destroy) }
    it { should have_many(:reservations).through(:reservation_tables) }
  end

  describe 'validations' do
    it { should validate_presence_of(:table_number) }
    it { should validate_presence_of(:capacity) }
    it { should validate_numericality_of(:capacity).only_integer.is_greater_than(0) }
    it { should define_enum_for(:shape).with_values(small: 0, long: 1, circle: 2) }
  end
end
