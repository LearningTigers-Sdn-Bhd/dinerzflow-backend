# frozen_string_literal: true

class AddCodeToCustomerVouchers < ActiveRecord::Migration[8.1]
  def change
    add_column :customer_vouchers, :code, :string
    add_index :customer_vouchers, :code
  end
end
