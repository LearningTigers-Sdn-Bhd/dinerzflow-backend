class DropImagesTable < ActiveRecord::Migration[8.1]
  def up
    drop_table :images
  end

  def down
    create_table :images do |t|
      t.uuid :image_token, null: false
      t.string :imageable_type, null: false
      t.bigint :imageable_id, null: false
      t.integer :position
      t.timestamps
    end
    add_index :images, :image_token, unique: true
    add_index :images, [ :imageable_type, :imageable_id ]
  end
end
