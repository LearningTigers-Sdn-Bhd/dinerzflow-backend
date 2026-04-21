# frozen_string_literal: true

require "rails_helper"

RSpec.describe CustomLabel, type: :model do
  describe "payload uniqueness" do
    it "allows the same payload across different restaurants" do
      first_restaurant = create(:restaurant)
      second_restaurant = create(:restaurant)

      first_label = create(:custom_label, restaurant: first_restaurant, label: "VIP")
      second_label = build(:custom_label, restaurant: second_restaurant, label: "VIP")

      expect(second_label).to be_valid
      second_label.save!
      expect(first_label.payload).to eq("vip")
      expect(second_label.payload).to eq("vip")
    end

    it "rejects duplicate payloads within the same restaurant" do
      restaurant = create(:restaurant)
      create(:custom_label, restaurant: restaurant, label: "Favorite Dish")

      duplicate_label = build(:custom_label, restaurant: restaurant, label: "Favorite-Dish")

      expect(duplicate_label).not_to be_valid
      expect(duplicate_label.errors[:payload]).to include("has already been taken")
    end
  end
end
