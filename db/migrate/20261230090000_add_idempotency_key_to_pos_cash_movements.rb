# frozen_string_literal: true

class AddIdempotencyKeyToPosCashMovements < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_column :pos_cash_movements, :idempotency_key, :string, if_not_exists: true
    add_index :pos_cash_movements, [ :pos_shift_id, :idempotency_key ], unique: true, algorithm: :concurrently, if_not_exists: true
  end
end
