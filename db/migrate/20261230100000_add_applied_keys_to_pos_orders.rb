# frozen_string_literal: true

class AddAppliedKeysToPosOrders < ActiveRecord::Migration[8.1]
  def change
    # The last requests that added a dish, so one that is sent twice adds it once.
    add_column :pos_orders, :applied_keys, :string, array: true, null: false, default: []
  end
end
