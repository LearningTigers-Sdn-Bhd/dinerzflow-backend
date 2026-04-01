# frozen_string_literal: true

class NormalizeVoucherBatches < ActiveRecord::Migration[8.1]
  def up
    # 1. Create Join Tables
    create_table :voucher_batch_vouchers do |t|
      t.references :voucher_batch, null: false, foreign_key: true
      t.references :voucher, null: false, foreign_key: true
      t.timestamps
    end

    create_table :voucher_batch_customers do |t|
      t.references :voucher_batch, null: false, foreign_key: true
      t.references :customer, null: false, foreign_key: true
      t.timestamps
    end

    # 2. Add Index
    add_index :customers, :phone unless index_exists?(:customers, :phone)

    # 3. DATA MIGRATION: Copy JSON data to relational tables
    say "Migrating existing batch data to join tables..."
    VoucherBatch.find_each do |batch|
      # Migrate Vouchers
      if batch.read_attribute(:voucher_ids).is_a?(Array)
        batch.read_attribute(:voucher_ids).each do |v_id|
          VoucherBatchVoucher.create(voucher_batch_id: batch.id, voucher_id: v_id)
        end
      end

      # Migrate Customers
      if batch.read_attribute(:customer_ids).is_a?(Array)
        batch.read_attribute(:customer_ids).each do |c_id|
          VoucherBatchCustomer.create(voucher_batch_id: batch.id, customer_id: c_id)
        end
      end
    end

    # 4. Remove old columns
    remove_column :voucher_batches, :voucher_ids, :jsonb
    remove_column :voucher_batches, :customer_ids, :jsonb
  end

  def down
    add_column :voucher_batches, :voucher_ids, :jsonb
    add_column :voucher_batches, :customer_ids, :jsonb

    # Reverse Data Migration
    VoucherBatch.find_each do |batch|
      batch.update_column(:voucher_ids, batch.voucher_batch_vouchers.pluck(:voucher_id))
      batch.update_column(:customer_ids, batch.voucher_batch_customers.pluck(:customer_id))
    end

    drop_table :voucher_batch_customers
    drop_table :voucher_batch_vouchers
  end
end
