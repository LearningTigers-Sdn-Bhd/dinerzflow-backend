# frozen_string_literal: true

class CreatePremises < ActiveRecord::Migration[8.1]
  def change
    create_table :premises do |t|
      t.uuid :public_id, null: false, default: -> { "gen_random_uuid()" }
      t.string :name, null: false
      t.string :slug, null: false
      t.text :description
      t.boolean :active_status, null: false, default: true
      t.boolean :payment_status, null: false, default: false
      t.string :webhook_url
      t.datetime :deleted_at

      t.timestamps
    end

    add_index :premises, :public_id, unique: true
    add_index :premises, :slug, unique: true
    add_index :premises, :deleted_at
  end
end
