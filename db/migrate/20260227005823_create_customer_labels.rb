# frozen_string_literal: true

class CreateCustomerLabels < ActiveRecord::Migration[8.1]
  def change
    create_table :customer_labels do |t|
      t.references :custom_label, null: false, foreign_key: true
      t.references :customer, null: false, foreign_key: true
      t.string :value

      t.timestamps
    end

    add_index :customer_labels, [ :custom_label_id, :customer_id ], unique: true
  end
end
