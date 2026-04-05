# frozen_string_literal: true

class AddTimezoneToRestaurants < ActiveRecord::Migration[8.1]
  def change
    add_column :restaurants, :timezone, :string, null: false, default: "Asia/Kuala_Lumpur"
  end
end
