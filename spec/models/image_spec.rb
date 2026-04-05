# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Image, type: :model do
  describe 'associations' do
    it 'belongs to an imageable polymorphic record' do
      image = described_class.reflect_on_association(:imageable)

      expect(image).not_to be_nil
      expect(image.macro).to eq(:belongs_to)
      expect(image.options[:polymorphic]).to eq(true)
    end
  end

  describe 'persistence' do
    it 'is invalid without an imageable' do
      image = described_class.new(image_token: SecureRandom.uuid, position: 1)

      expect(image).not_to be_valid
      expect(image.errors[:imageable]).to be_present
    end

    it 'can belong to a user' do
      user = create(:user)
      image = described_class.new(imageable: user, image_token: SecureRandom.uuid, position: 1)

      expect(image).to be_valid
      expect { image.save! }.not_to raise_error
      expect(image.imageable).to eq(user)
    end

    it 'can belong to a restaurant' do
      restaurant = create(:restaurant)
      image = described_class.new(imageable: restaurant, image_token: SecureRandom.uuid, position: 1)

      expect(image).to be_valid
      expect { image.save! }.not_to raise_error
      expect(image.imageable).to eq(restaurant)
    end
  end
end
