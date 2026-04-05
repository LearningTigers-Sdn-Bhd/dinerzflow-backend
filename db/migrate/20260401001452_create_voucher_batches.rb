# frozen_string_literal: true

class CreateVoucherBatches < ActiveRecord::Migration[8.1]
  def change
    create_table :voucher_batches do |t|
      t.references :restaurant, null: false, foreign_key: true
      t.string :public_id
      t.jsonb :voucher_ids
      t.jsonb :customer_ids
      t.string :scope
      t.string :event_message

      t.timestamps
    end
    add_index :voucher_batches, :public_id
  end
end
