class CreateCustomerSyncedIds < ActiveRecord::Migration[8.1]
  def change
    create_table :customer_synced_ids do |t|
      t.references :customer, null: false, foreign_key: true
      t.string :brand_name, null: false
      t.string :external_id, null: false
      t.jsonb :metadata, default: {}, null: false

      t.timestamps
    end

    add_index :customer_synced_ids, [ :customer_id, :brand_name ], unique: true
    add_index :customer_synced_ids, [ :brand_name, :external_id ], unique: true
  end
end
