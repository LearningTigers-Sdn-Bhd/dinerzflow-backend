# frozen_string_literal: true

class CreateRestaurantFeatures < ActiveRecord::Migration[8.1]
  def change
    create_table :restaurant_features do |t|
      t.references :restaurant, null: false, foreign_key: true
      t.integer :feature, null: false

      t.timestamps
    end
    add_index :restaurant_features, [ :restaurant_id, :feature ], unique: true
  end
end
