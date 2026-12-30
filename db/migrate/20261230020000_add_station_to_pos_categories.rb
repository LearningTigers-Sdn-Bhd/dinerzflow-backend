# frozen_string_literal: true

class AddStationToPosCategories < ActiveRecord::Migration[8.1]
  def change
    # Where the dishes are made, such as Bar. Blank means every kitchen screen shows them.
    add_column :pos_categories, :station, :string
  end
end
