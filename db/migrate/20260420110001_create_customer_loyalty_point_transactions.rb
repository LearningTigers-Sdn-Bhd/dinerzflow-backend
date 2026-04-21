# frozen_string_literal: true

class CreateCustomerLoyaltyPointTransactions < ActiveRecord::Migration[8.1]
  def change
    create_table :customer_loyalty_point_transactions do |t|
      t.references :customer, null: false, foreign_key: true
      t.integer :points, null: false
      t.string :transaction_type, null: false
      t.references :source, polymorphic: true, null: true
      t.text :note
      t.jsonb :metadata, null: false, default: {}
      t.datetime :created_at, null: false, default: -> { "CURRENT_TIMESTAMP" }
    end

    add_index :customer_loyalty_point_transactions, :transaction_type
  end
end
