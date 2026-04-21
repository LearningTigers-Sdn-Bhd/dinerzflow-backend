# frozen_string_literal: true

class AddReferenceIdToCustomerLoyaltyPointTransactions < ActiveRecord::Migration[8.0]
  def up
    add_column :customer_loyalty_point_transactions, :reference_id, :string

    execute <<~SQL
      UPDATE customer_loyalty_point_transactions
      SET reference_id = 'ref-' || LPAD(id::text, 10, '0')
      WHERE reference_id IS NULL
    SQL

    change_column_null :customer_loyalty_point_transactions, :reference_id, false
    add_index :customer_loyalty_point_transactions, :reference_id, unique: true
  end

  def down
    remove_index :customer_loyalty_point_transactions, :reference_id
    remove_column :customer_loyalty_point_transactions, :reference_id
  end
end
