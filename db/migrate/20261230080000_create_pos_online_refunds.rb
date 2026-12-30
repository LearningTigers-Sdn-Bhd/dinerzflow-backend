# frozen_string_literal: true

class CreatePosOnlineRefunds < ActiveRecord::Migration[8.1]
  def change
    create_table :pos_online_refunds do |t|
      # Also the idempotency key at the gateway.
      t.uuid :public_id, null: false, default: -> { "gen_random_uuid()" }, index: { unique: true }
      t.references :restaurant, null: false, foreign_key: true
      t.references :pos_order, null: false, foreign_key: { on_delete: :cascade }
      # The payment that is refunded.
      t.references :pos_payment, null: false, foreign_key: { on_delete: :cascade }
      t.references :pos_register, foreign_key: { on_delete: :nullify }
      t.references :user, null: false, foreign_key: true
      t.integer :status, null: false, default: 0
      t.decimal :amount, precision: 10, scale: 2, null: false
      t.string :reason, null: false
      t.string :idempotency_key, null: false
      t.string :gateway_refund_id
      t.string :error
      t.timestamps
      t.index [ :status, :updated_at ]
      t.check_constraint "amount > 0", name: "pos_online_refunds_amount_positive"
    end

    # One bill has one payment page at a time, so nobody can pay it twice.
    add_index :pos_online_payments, :pos_order_id, unique: true, where: "status = 0", name: "index_pos_online_payments_one_pending"
  end
end
