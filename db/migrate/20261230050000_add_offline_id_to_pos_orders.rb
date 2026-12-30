# frozen_string_literal: true

class AddOfflineIdToPosOrders < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    # Chosen by the till that sold without internet, so sending the sale twice records it once.
    add_column :pos_orders, :offline_id, :uuid, if_not_exists: true
    add_index :pos_orders, [ :restaurant_id, :offline_id ], unique: true, where: "offline_id IS NOT NULL",
      algorithm: :concurrently, if_not_exists: true
  end
end
