require 'rails_helper'

RSpec.describe RestaurantFeature, type: :model do
  describe 'associations' do
    it { should belong_to(:restaurant) }
  end

  describe 'enums' do
    it { should define_enum_for(:feature).with_values(table_reservation: 0, surprise_mechanics: 1) }
  end

  describe 'validations' do
    it { should validate_presence_of(:feature) }

    context 'uniqueness' do
      let(:restaurant) { create(:restaurant) }
      let!(:existing_feature) { create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation) }

      it 'validates uniqueness of feature scoped to restaurant' do
        new_feature = build(:restaurant_feature, restaurant: restaurant, feature: :table_reservation)
        expect(new_feature).not_to be_valid
        expect(new_feature.errors[:feature]).to include('has already been taken')
      end

      it 'allows different features for the same restaurant' do
        new_feature = build(:restaurant_feature, restaurant: restaurant, feature: :surprise_mechanics)
        expect(new_feature).to be_valid
      end

      it 'allows the same feature for different restaurants' do
        other_restaurant = create(:restaurant)
        new_feature = build(:restaurant_feature, restaurant: other_restaurant, feature: :table_reservation)
        expect(new_feature).to be_valid
      end
    end
  end
end
