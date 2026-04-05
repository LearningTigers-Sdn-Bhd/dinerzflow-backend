# frozen_string_literal: true

class CreateCustomerVouchers < ActiveRecord::Migration[8.1]
  def change
    create_table :customer_vouchers do |t|
      t.references :customer, null: false, foreign_key: true
      t.references :voucher, null: false, foreign_key: true
      t.uuid :public_id, default: -> { "gen_random_uuid()" }, null: false
      t.datetime :distributed_at, null: false, default: -> { "CURRENT_TIMESTAMP" }
      t.datetime :redeemed_at
      t.integer :redeem_count, default: 0, null: false

      t.timestamps
    end

    add_index :customer_vouchers, :public_id, unique: true
    add_index :customer_vouchers, [ :customer_id, :voucher_id ], unique: true
  end
end
