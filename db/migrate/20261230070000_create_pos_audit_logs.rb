# frozen_string_literal: true

class CreatePosAuditLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :pos_audit_logs do |t|
      t.references :restaurant, null: false, foreign_key: true, index: false
      t.references :pos_order, null: false, foreign_key: { on_delete: :cascade }
      t.references :user, null: false, foreign_key: true
      t.integer :action, null: false
      t.string :detail
      t.decimal :amount, precision: 10, scale: 2, null: false, default: 0
      t.string :reason
      t.datetime :created_at, null: false
      t.index [ :restaurant_id, :created_at ]
    end

    # The kitchen had this dish when it was voided, and has not confirmed yet that it stopped.
    add_column :pos_order_lines, :void_alert, :boolean, null: false, default: false
  end
end
