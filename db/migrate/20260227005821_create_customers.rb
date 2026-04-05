# frozen_string_literal: true

class CreateCustomers < ActiveRecord::Migration[8.1]
  def change
    create_table :customers do |t|
      t.references :restaurant, null: false, foreign_key: true
      t.uuid :public_id, null: false, default: -> { "gen_random_uuid()" }
      t.string :email
      t.string :phone
      t.string :gender
      t.integer :age
      t.datetime :deleted_at

      t.timestamps
    end

    add_index :customers, :public_id, unique: true
    add_index :customers, :deleted_at
    add_index :customers, [ :restaurant_id, :email ], unique: true, where: "email IS NOT NULL"
  end
end
