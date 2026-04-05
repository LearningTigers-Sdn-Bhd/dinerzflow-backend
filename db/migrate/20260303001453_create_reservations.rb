# frozen_string_literal: true

class CreateReservations < ActiveRecord::Migration[8.1]
  def change
    create_table :reservations do |t|
      t.references :customer, null: false, foreign_key: true
      t.integer :party_size, null: false
      t.datetime :start_time, null: false
      t.datetime :end_time, null: false
      t.integer :status, null: false, default: 0 # 0:pending, 1:confirmed, 2:cancelled, 3:moved
      t.text :notes

      t.timestamps
    end
  end
end
