# frozen_string_literal: true

require 'rails_helper'

RSpec.describe RestaurantFeature, type: :model do
  describe 'associations' do
    it { should belong_to(:restaurant) }
  end

  describe 'enums' do
    it { should define_enum_for(:feature).with_values(table_reservation: 0, surprise_mechanics: 1, expose_api_docs: 2, pos_system_integration: 3) }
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

      context 'table_reservation' do
        it 'returns a Features::TableReservationConfig instance' do
          feature = build(:restaurant_feature, feature: :table_reservation)
          expect(feature.feature_config).to be_a(Features::TableReservationConfig)
        end

        it 'validates config via the feature_config object' do
          feature = build(:restaurant_feature, feature: :table_reservation, config: { "open_hour" => "invalid" })
          expect(feature).not_to be_valid
          expect(feature.errors[:config]).to include("open_hour must be in HH:MM format")
        end
      end

      context 'other features' do
        it 'returns an OpenStruct for unknown features' do
          feature = build(:restaurant_feature, feature: :surprise_mechanics, config: { foo: 'bar' })
          expect(feature.feature_config).to be_a(OpenStruct)
          expect(feature.feature_config.foo).to eq('bar')
        end
      end
    end
  end
end
