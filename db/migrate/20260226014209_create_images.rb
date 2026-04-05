# frozen_string_literal: true

class CreateImages < ActiveRecord::Migration[8.1]
  def change
    create_table :images do |t|
      t.references :imageable, polymorphic: true, null: false
      t.uuid :image_token, null: false
      t.integer :position

      t.timestamps
    end
    add_index :images, :image_token, unique: true
  end
end
