# frozen_string_literal: true

class CreateApiKeys < ActiveRecord::Migration[8.1]
  def change
    create_table :api_keys do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false
      t.text :token_encrypted, null: false
      t.string :token_digest, null: false
      t.string :key_prefix, null: false
      t.datetime :expired_at
      t.datetime :last_used_at

      t.timestamps
    end

    add_index :api_keys, :token_digest, unique: true
  end
end
