# frozen_string_literal: true

class RenamePremisesToRestaurants < ActiveRecord::Migration[8.1]
  def change
    rename_table :premises, :restaurants
    rename_table :premise_users, :restaurant_users
    rename_column :restaurant_users, :premise_id, :restaurant_id

    # Update polymorphic references in images table
    reversible do |dir|
      dir.up do
        execute "UPDATE images SET imageable_type = 'Restaurant' WHERE imageable_type = 'Premise'"
      end
      dir.down do
        execute "UPDATE images SET imageable_type = 'Premise' WHERE imageable_type = 'Restaurant'"
      end
    end
  end
end
