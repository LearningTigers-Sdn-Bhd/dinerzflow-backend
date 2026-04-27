# frozen_string_literal: true

class AddPublicIdToReservations < ActiveRecord::Migration[8.0]
  def up
    add_column :reservations, :public_id, :uuid, default: "gen_random_uuid()", null: false
    add_index :reservations, :public_id, unique: true
  end

  def down
    remove_index :reservations, :public_id
    remove_column :reservations, :public_id
  end
end
