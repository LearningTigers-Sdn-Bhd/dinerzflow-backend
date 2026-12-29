# frozen_string_literal: true

class CreatePosTables < ActiveRecord::Migration[8.1]
  def change
    create_table :pos_categories do |t|
      t.references :restaurant, null: false, foreign_key: true
      t.string :name, null: false
      t.integer :position, null: false, default: 0
      t.timestamps
    end

    create_table :pos_items do |t|
      t.references :restaurant, null: false, foreign_key: true
      t.references :pos_category, null: false, foreign_key: true
      t.string :name, null: false
      t.decimal :price, precision: 10, scale: 2, null: false
      t.boolean :is_available, null: false, default: true
      t.jsonb :modifier_groups, null: false, default: []
      t.timestamps
    end

    create_table :pos_shifts do |t|
      t.references :restaurant, null: false, foreign_key: true, index: false
      t.references :opened_by, null: false, foreign_key: { to_table: :users }
      t.references :closed_by, foreign_key: { to_table: :users }
      t.decimal :opening_cash, precision: 10, scale: 2, null: false, default: 0
      t.decimal :expected_cash, precision: 10, scale: 2
      t.decimal :counted_cash, precision: 10, scale: 2
      t.string :closing_note
      t.datetime :closed_at
      t.timestamps
      t.index [ :restaurant_id, :created_at ]
      t.index :restaurant_id, unique: true, where: "closed_at IS NULL", name: "index_pos_shifts_one_open_per_restaurant"
    end

    create_table :pos_cash_movements do |t|
      t.references :pos_shift, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.integer :kind, null: false
      t.decimal :amount, precision: 10, scale: 2, null: false
      t.string :reason, null: false
      t.timestamps
    end

    create_table :pos_orders do |t|
      t.uuid :public_id, null: false, default: -> { "gen_random_uuid()" }
      t.references :restaurant, null: false, foreign_key: true, index: false
      t.references :table, foreign_key: { on_delete: :nullify }
      t.references :customer, foreign_key: { on_delete: :nullify }
      t.references :customer_voucher, foreign_key: { on_delete: :nullify }
      t.references :opened_by, null: false, foreign_key: { to_table: :users }
      t.integer :number, null: false
      t.integer :order_type, null: false, default: 0
      t.integer :status, null: false, default: 0
      t.integer :guests, null: false, default: 1
      t.string :note
      t.integer :discount_type
      t.decimal :discount_value, precision: 10, scale: 2
      t.string :discount_reason
      t.decimal :service_charge_rate, precision: 5, scale: 2, null: false, default: 0
      t.decimal :tax_rate, precision: 5, scale: 2, null: false, default: 0
      t.decimal :subtotal, precision: 10, scale: 2, null: false, default: 0
      t.decimal :discount_amount, precision: 10, scale: 2, null: false, default: 0
      t.decimal :service_charge_amount, precision: 10, scale: 2, null: false, default: 0
      t.decimal :tax_amount, precision: 10, scale: 2, null: false, default: 0
      t.decimal :total, precision: 10, scale: 2, null: false, default: 0
      t.string :void_reason
      t.datetime :closed_at
      t.timestamps
      t.index :public_id, unique: true
      t.index [ :restaurant_id, :number ], unique: true
      t.index [ :restaurant_id, :status, :closed_at ]
    end

    create_table :pos_order_lines do |t|
      t.references :pos_order, null: false, foreign_key: true
      t.references :pos_item, foreign_key: { on_delete: :nullify }
      t.string :name, null: false
      t.decimal :unit_price, precision: 10, scale: 2, null: false
      t.integer :quantity, null: false, default: 1
      t.jsonb :modifiers, null: false, default: []
      t.string :note
      t.integer :status, null: false, default: 0
      t.string :void_reason
      t.datetime :sent_at
      t.timestamps
      t.check_constraint "quantity > 0", name: "pos_order_lines_quantity_positive"
    end

    create_table :pos_payments do |t|
      t.references :pos_order, null: false, foreign_key: true, index: false
      t.references :pos_shift, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.references :refund_of, foreign_key: { to_table: :pos_payments, on_delete: :cascade }
      t.integer :payment_method, null: false
      t.decimal :amount, precision: 10, scale: 2, null: false
      t.decimal :rounding, precision: 4, scale: 2, null: false, default: 0
      t.decimal :tendered, precision: 10, scale: 2
      t.string :reference
      t.string :reason
      t.string :idempotency_key, null: false
      t.timestamps
      t.index [ :pos_order_id, :idempotency_key ], unique: true
      t.check_constraint "amount > 0", name: "pos_payments_amount_positive"
    end
  end
end
