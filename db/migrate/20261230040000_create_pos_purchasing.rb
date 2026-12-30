# frozen_string_literal: true

class CreatePosPurchasing < ActiveRecord::Migration[8.1]
  def change
    create_table :pos_suppliers do |t|
      t.references :restaurant, null: false, foreign_key: true, index: false
      t.string :name, null: false
      t.string :phone
      t.string :email
      t.timestamps
      t.index [ :restaurant_id, :name ], unique: true
    end

    create_table :pos_purchase_orders do |t|
      t.references :restaurant, null: false, foreign_key: true
      t.references :pos_supplier, null: false, foreign_key: true
      t.references :user, foreign_key: { on_delete: :nullify }
      t.integer :status, null: false, default: 0
      t.string :note
      t.datetime :received_at
      t.timestamps
    end

    create_table :pos_purchase_order_lines do |t|
      t.references :pos_purchase_order, null: false, foreign_key: { on_delete: :cascade }
      # The name and unit are copied, so an old order still reads right after the ingredient is gone.
      t.references :pos_ingredient, foreign_key: { on_delete: :nullify }
      t.string :name, null: false
      t.string :unit, null: false
      t.decimal :quantity, precision: 14, scale: 3, null: false
      t.decimal :received_quantity, precision: 14, scale: 3
      t.decimal :total_cost, precision: 12, scale: 2, null: false
    end
  end
end
