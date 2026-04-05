# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Reservation, type: :model do
  describe 'associations' do
    it { should belong_to(:customer) }
    it { should have_many(:reservation_tables).dependent(:destroy) }
    it { should have_many(:tables).through(:reservation_tables) }
  end

  describe 'validations' do
    it { should validate_presence_of(:party_size) }
    it { should validate_numericality_of(:party_size).only_integer.is_greater_than(0) }
    it { should validate_presence_of(:start_time) }
    it { should validate_presence_of(:end_time) }
    it { should define_enum_for(:status).with_values(pending: 0, confirmed: 1, cancelled: 2, moved: 3, seated: 4, cleared: 5) }
  end
end
