# frozen_string_literal: true

class AddUniqueIndexToCustomLabelsPayloadPerRestaurant < ActiveRecord::Migration[8.1]
  def change
    add_index :custom_labels, [ :restaurant_id, :payload ], unique: true, name: "index_custom_labels_on_restaurant_id_and_payload"
  end
end
