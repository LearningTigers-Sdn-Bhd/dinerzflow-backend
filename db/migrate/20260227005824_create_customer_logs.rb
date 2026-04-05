# frozen_string_literal: true

class CreateCustomerLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :customer_logs do |t|
      t.references :customer, null: false, foreign_key: true
      t.string :action_name, null: false
      t.text :action_description

      t.datetime :created_at, null: false, default: -> { "CURRENT_TIMESTAMP" }
    end
  end
end
