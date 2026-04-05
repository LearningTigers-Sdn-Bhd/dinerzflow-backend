# frozen_string_literal: true

class BackfillCodesInCustomerVouchers < ActiveRecord::Migration[8.0]
  def up
    CustomerVoucher.where(code: nil).find_each do |cv|
      loop do
        code = SecureRandom.alphanumeric(8).upcase
        unless CustomerVoucher.exists?(code: code)
          cv.update_column(:code, code)
          break
        end
      end
    end

    # Now that we've backfilled, make it non-nullable and add uniqueness constraint
    change_column_null :customer_vouchers, :code, false
    remove_index :customer_vouchers, :code
    add_index :customer_vouchers, :code, unique: true
  end

  def down
    change_column_null :customer_vouchers, :code, true
    remove_index :customer_vouchers, :code
    add_index :customer_vouchers, :code
  end
end
