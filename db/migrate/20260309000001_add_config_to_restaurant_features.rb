# frozen_string_literal: true

class AddConfigToRestaurantFeatures < ActiveRecord::Migration[8.1]
  def change
    add_column :restaurant_features, :config, :jsonb, default: {}, null: false
  end
end
