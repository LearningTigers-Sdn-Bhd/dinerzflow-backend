# frozen_string_literal: true

class AddIsEnabledToRestaurantFeatures < ActiveRecord::Migration[8.0]
  def change
    add_column :restaurant_features, :is_enabled, :boolean, null: false, default: true
  end
end
