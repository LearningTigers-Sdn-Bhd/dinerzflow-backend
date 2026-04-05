# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Section, type: :model do
  describe 'associations' do
    it { should belong_to(:restaurant) }
    it { should have_many(:tables).dependent(:destroy) }
  end

  describe 'validations' do
    it { should validate_presence_of(:name) }
  end

  it 'has a public_id' do
    section = create(:section)
    expect(section.public_id).to be_present
  end
end
