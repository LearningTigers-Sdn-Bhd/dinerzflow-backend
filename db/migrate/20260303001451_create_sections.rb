# frozen_string_literal: true

class CreateSections < ActiveRecord::Migration[8.1]
  def change
    create_table :sections do |t|
      t.string :name, null: false
      t.references :restaurant, null: false, foreign_key: true
      t.uuid :public_id, null: false, default: -> { "gen_random_uuid()" }

      t.timestamps
    end

    add_index :sections, :public_id, unique: true
  end
end
