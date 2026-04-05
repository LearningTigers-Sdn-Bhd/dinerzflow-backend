# frozen_string_literal: true

class CreateVouchers < ActiveRecord::Migration[8.1]
  def change
    create_table :vouchers do |t|
      t.references :restaurant, null: false, foreign_key: true
      t.string :name, null: false
      t.uuid :public_id, null: false, default: -> { "gen_random_uuid()" }
      t.string :code, null: false
      t.text :description
      t.integer :voucher_type, null: false, default: 0 # 0: percentage, 1: fixed, 2: free-items
      t.decimal :value, precision: 10, scale: 2
      t.boolean :active_status, null: false, default: true
      t.datetime :valid_from
      t.datetime :valid_until
      t.boolean :is_limited, null: false, default: false
      t.integer :count_limit
      t.integer :max_redemption, null: false, default: 1
      t.datetime :deleted_at

      t.timestamps
    end

    add_index :vouchers, :public_id, unique: true
    add_index :vouchers, [ :restaurant_id, :code ], unique: true
    add_index :vouchers, :deleted_at
  end
end
