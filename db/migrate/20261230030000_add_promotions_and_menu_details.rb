# frozen_string_literal: true

class AddPromotionsAndMenuDetails < ActiveRecord::Migration[8.1]
  def change
    create_table :pos_promotions do |t|
      t.references :restaurant, null: false, foreign_key: true
      # Blank means the whole menu.
      t.references :pos_category, foreign_key: { on_delete: :cascade }
      t.string :name, null: false
      t.decimal :percent_off, precision: 5, scale: 2, null: false
      t.boolean :enabled, null: false, default: true
      # 0 is Sunday. Times are HH:MM on the clock of the restaurant.
      t.integer :days, array: true, null: false, default: [ 0, 1, 2, 3, 4, 5, 6 ]
      t.string :starts_at
      t.string :ends_at
      t.date :valid_from
      t.date :valid_until
      t.timestamps
      t.check_constraint "percent_off > 0 AND percent_off <= 100", name: "pos_promotions_percent_off_range"
    end

    change_table :pos_categories, bulk: true do |t|
      # When diners can order from this category by QR code. Blank means always.
      t.string :starts_at
      t.string :ends_at
      t.jsonb :translations, null: false, default: {}
    end
    add_column :pos_items, :translations, :jsonb, null: false, default: {}
    add_column :pos_order_lines, :promotion, :string
  end
end
