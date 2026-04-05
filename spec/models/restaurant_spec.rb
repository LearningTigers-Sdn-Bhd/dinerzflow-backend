# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Restaurant, type: :model do
  describe 'associations' do
    it { should have_many(:restaurant_users).dependent(:destroy) }
    it { should have_many(:users).through(:restaurant_users) }
    it { should have_many(:images).dependent(:destroy) }
    it { should have_many(:vouchers).dependent(:destroy) }
    it { should have_many(:customers).dependent(:destroy) }
    it { should have_many(:restaurant_features).dependent(:destroy) }
    it { should have_many(:custom_labels).dependent(:destroy) }
  end

  describe 'validations' do
    it { should validate_presence_of(:name) }
    it { should validate_presence_of(:timezone) }

    it 'generates a unique slug from name' do
      restaurant1 = create(:restaurant, name: 'Original Name')
      restaurant2 = create(:restaurant, name: 'Original Name')

      expect(restaurant1.slug).to eq('original-name')
      expect(restaurant2.slug).to eq('original-name-1')
    end

    context 'uniqueness' do
      subject { create(:restaurant) }
      it { should validate_uniqueness_of(:public_id).case_insensitive.on(:update) }
    end

    it 'accepts a valid ActiveSupport timezone' do
      restaurant = build(:restaurant, timezone: 'UTC')

      expect(restaurant).to be_valid
    end

    it 'rejects an invalid timezone name' do
      restaurant = build(:restaurant, timezone: 'Mars/Olympus')

      expect(restaurant).not_to be_valid
      expect(restaurant.errors[:timezone]).to include('is not a valid timezone')
    end
  end

  describe 'nested attributes' do
    it { should accept_nested_attributes_for(:custom_labels).allow_destroy(true) }
    it { should accept_nested_attributes_for(:restaurant_features).allow_destroy(true) }
  end
end
