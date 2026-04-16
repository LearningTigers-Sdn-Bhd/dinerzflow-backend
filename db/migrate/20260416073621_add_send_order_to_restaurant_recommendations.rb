class AddSendOrderToRestaurantRecommendations < ActiveRecord::Migration[8.1]
  INDEX_NAME = "idx_restaurant_recommendations_restaurant_send_order"
  CHECK_CONSTRAINT_NAME = "restaurant_recommendations_send_order_positive"

  def up
    add_column :restaurant_recommendations, :send_order, :integer

    execute <<~SQL.squish
      UPDATE restaurant_recommendations AS recommendation
      SET send_order = ranked.send_order
      FROM (
        SELECT
          id,
          ROW_NUMBER() OVER (
            PARTITION BY restaurant_id
            ORDER BY created_at DESC, id DESC
          ) AS send_order
        FROM restaurant_recommendations
      ) AS ranked
      WHERE recommendation.id = ranked.id
    SQL

    change_column_null :restaurant_recommendations, :send_order, false

    add_check_constraint :restaurant_recommendations,
      "send_order > 0",
      name: CHECK_CONSTRAINT_NAME

    add_index :restaurant_recommendations,
      [ :restaurant_id, :send_order ],
      unique: true,
      name: INDEX_NAME
  end

  def down
    remove_index :restaurant_recommendations, name: INDEX_NAME
    remove_check_constraint :restaurant_recommendations, name: CHECK_CONSTRAINT_NAME
    remove_column :restaurant_recommendations, :send_order
  end
end
