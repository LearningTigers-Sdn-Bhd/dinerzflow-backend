# frozen_string_literal: true

class NormalizeVoucherBatches < ActiveRecord::Migration[8.1]
  def change
    # 1. Create Join Table for Vouchers
    create_table :voucher_batch_vouchers do |t|
      t.references :voucher_batch, null: false, foreign_key: true
      t.references :voucher, null: false, foreign_key: true
      t.timestamps
    end

    # 2. Create Join Table for Customers (Selective)
    create_table :voucher_batch_customers do |t|
      t.references :voucher_batch, null: false, foreign_key: true
      t.references :customer, null: false, foreign_key: true
      t.timestamps
    end

    # 3. Add Safe Non-Unique Index to Customers Phone
    add_index :customers, :phone unless index_exists?(:customers, :phone)

    # 4. Cleanup old JSONB columns
    remove_column :voucher_batches, :voucher_ids, :jsonb
    remove_column :voucher_batches, :customer_ids, :jsonb
  end
end
