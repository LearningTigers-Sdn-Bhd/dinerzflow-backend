# frozen_string_literal: true

class CreatePremiseUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :premise_users do |t|
      t.references :premise, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.integer :role, null: false, default: 0

      t.timestamps
    end

    add_index :premise_users, %i[premise_id user_id], unique: true
  end
end
