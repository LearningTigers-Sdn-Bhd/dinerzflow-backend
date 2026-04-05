# frozen_string_literal: true

class CreateCustomLabels < ActiveRecord::Migration[8.1]
  def change
    create_table :custom_labels do |t|
      t.references :restaurant, null: false, foreign_key: true
      t.string :label, null: false
      t.string :payload, null: false

      t.timestamps
    end
  end
end
