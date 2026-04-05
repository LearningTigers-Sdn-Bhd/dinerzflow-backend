# frozen_string_literal: true

class CreateTables < ActiveRecord::Migration[8.1]
  def change
    create_table :tables do |t|
      t.references :section, null: false, foreign_key: true
      t.string :table_number, null: false
      t.integer :capacity, null: false
      t.integer :shape, null: false, default: 0 # 0:small, 1:long, 2:circle
      t.float :pos_x, default: 0.0
      t.float :pos_y, default: 0.0
      t.boolean :maintenance_status, null: false, default: false

      t.timestamps
    end
  end
end
