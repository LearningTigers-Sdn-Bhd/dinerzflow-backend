# frozen_string_literal: true

class CreateCustomerVoucherRedemptions < ActiveRecord::Migration[8.1]
  def up
    create_table :customer_voucher_redemptions do |t|
      t.references :customer_voucher, null: false, foreign_key: true
      t.references :redeemer, null: true, foreign_key: { to_table: :users }
      t.datetime :redeemed_at, null: false, default: -> { 'CURRENT_TIMESTAMP' }
      t.decimal :original_transaction_amount, precision: 10, scale: 2
      t.decimal :final_transaction_amount, precision: 10, scale: 2
      t.decimal :discounted_transaction_amount, precision: 10, scale: 2

      t.timestamps
    end

    # Migrate existing data
    execute <<-SQL
      INSERT INTO customer_voucher_redemptions (customer_voucher_id, redeemed_at, created_at, updated_at)
      SELECT id, redeemed_at, redeemed_at, redeemed_at
      FROM customer_vouchers
      WHERE redeem_count > 0;
    SQL

    remove_column :customer_vouchers, :redeem_count
    remove_column :customer_vouchers, :redeemed_at
  end

  def down
    add_column :customer_vouchers, :redeem_count, :integer, default: 0, null: false
    add_column :customer_vouchers, :redeemed_at, :datetime

    # Revert data (this is lossy for multiple redemptions, but it's the best we can do for down)
    execute <<-SQL
      UPDATE customer_vouchers cv
      SET redeem_count = (SELECT COUNT(*) FROM customer_voucher_redemptions r WHERE r.customer_voucher_id = cv.id),
          redeemed_at = (SELECT MAX(redeemed_at) FROM customer_voucher_redemptions r WHERE r.customer_voucher_id = cv.id);
    SQL

    drop_table :customer_voucher_redemptions
  end
end
