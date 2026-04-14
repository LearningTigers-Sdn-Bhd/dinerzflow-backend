class CreateRestaurantRecommendations < ActiveRecord::Migration[8.1]
  def change
    create_table :restaurant_recommendations do |t|
      t.string :public_id, null: false
      t.references :restaurant, null: false, foreign_key: true
      t.string :name, null: false
      t.integer :media_type, null: false, default: 0
      t.text :message

      t.timestamps
    end

    add_index :restaurant_recommendations, :public_id, unique: true
    add_index :restaurant_recommendations, :media_type
  end
end
