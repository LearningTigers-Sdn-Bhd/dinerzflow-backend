# frozen_string_literal: true

class CompletePos < ActiveRecord::Migration[8.1]
  def up
    create_table :pos_registers do |t|
      t.references :restaurant, null: false, foreign_key: true, index: false
      t.string :name, null: false
      t.timestamps
      t.index [ :restaurant_id, :name ], unique: true
    end

    add_reference :pos_shifts, :pos_register, foreign_key: true, index: false
    execute <<~SQL.squish
      INSERT INTO pos_registers (restaurant_id, name, created_at, updated_at)
      SELECT DISTINCT restaurant_id, 'Till 1', now(), now() FROM pos_shifts
    SQL
    execute <<~SQL.squish
      UPDATE pos_shifts SET pos_register_id = pos_registers.id
      FROM pos_registers WHERE pos_registers.restaurant_id = pos_shifts.restaurant_id
    SQL
    change_column_null :pos_shifts, :pos_register_id, false
    remove_index :pos_shifts, name: "index_pos_shifts_one_open_per_restaurant"
    add_index :pos_shifts, :pos_register_id, unique: true, where: "closed_at IS NULL", name: "index_pos_shifts_one_open_per_register"
    add_index :pos_shifts, :pos_register_id

    create_table :pos_ingredients do |t|
      t.references :restaurant, null: false, foreign_key: true, index: false
      t.string :name, null: false
      t.string :unit, null: false
      t.decimal :stock, precision: 14, scale: 3, null: false, default: 0
      t.decimal :low_stock_threshold, precision: 14, scale: 3
      t.decimal :unit_cost, precision: 12, scale: 4, null: false, default: 0
      t.timestamps
      t.index [ :restaurant_id, :name ], unique: true
    end

    create_table :pos_recipe_lines do |t|
      t.references :pos_item, null: false, foreign_key: true
      t.references :pos_ingredient, null: false, foreign_key: true
      # Both are null when the ingredient is in every portion, whatever the diner chooses.
      t.string :modifier_group
      t.string :modifier_option
      t.decimal :quantity, precision: 14, scale: 3, null: false
      t.timestamps
      t.check_constraint "quantity > 0", name: "pos_recipe_lines_quantity_positive"
    end

    create_table :pos_stock_movements do |t|
      t.references :pos_ingredient, null: false, foreign_key: true, index: false
      t.references :user, foreign_key: true
      t.references :pos_order_line, foreign_key: { on_delete: :nullify }
      t.integer :kind, null: false
      t.decimal :quantity, precision: 14, scale: 3, null: false
      t.decimal :unit_cost, precision: 12, scale: 4, null: false
      t.string :reason
      t.timestamps
      t.index [ :pos_ingredient_id, :created_at ]
    end

    create_table :pos_einvoice_profiles do |t|
      t.references :restaurant, null: false, foreign_key: true, index: { unique: true }
      t.boolean :enabled, null: false, default: false
      t.integer :environment, null: false, default: 0
      t.string :client_id
      t.text :client_secret
      %i[legal_name tin registration_number sst_number msic_code business_activity email phone
         address city postcode state_code].each { |column| t.string column }
      t.timestamps
    end

    create_table :pos_einvoices do |t|
      t.references :restaurant, null: false, foreign_key: true, index: false
      t.references :pos_order, foreign_key: { on_delete: :nullify }
      t.references :original, foreign_key: { to_table: :pos_einvoices, on_delete: :nullify }
      t.integer :kind, null: false
      t.integer :status, null: false, default: 0
      t.string :internal_id, null: false
      t.text :buyer
      t.jsonb :lines, null: false, default: []
      t.decimal :amount, precision: 14, scale: 2, null: false
      t.date :period
      t.string :submission_uid
      t.string :uuid
      t.string :long_id
      t.string :error
      t.string :cancel_reason
      t.datetime :submitted_at
      t.datetime :validated_at
      t.timestamps
      t.index [ :restaurant_id, :created_at ]
      t.index :internal_id, unique: true
      t.index :status, where: "status IN (0, 1)", name: "index_pos_einvoices_unfinished"
    end

    change_table :pos_orders, bulk: true do |t|
      t.references :discount_line, foreign_key: { to_table: :pos_order_lines, on_delete: :nullify }
      t.references :voucher_redemption, foreign_key: { to_table: :customer_voucher_redemptions, on_delete: :nullify }
      t.references :pos_einvoice, foreign_key: { on_delete: :nullify }
      t.integer :points_returned, null: false, default: 0
    end
    # Guests who order from the table QR code have no user.
    change_column_null :pos_orders, :opened_by_id, true

    change_table :pos_order_lines, bulk: true do |t|
      t.string :guest_batch
      t.decimal :unit_cost, precision: 12, scale: 4, null: false, default: 0
      t.jsonb :consumption, null: false, default: []
    end
    add_index :pos_order_lines, :guest_batch, where: "guest_batch IS NOT NULL"

    change_table :pos_payments, bulk: true do |t|
      t.decimal :tip, precision: 10, scale: 2, null: false, default: 0
      t.references :pos_einvoice, foreign_key: { on_delete: :nullify }
    end

    add_column :tables, :qr_token, :uuid, null: false, default: -> { "gen_random_uuid()" }
    add_index :tables, :qr_token, unique: true
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
