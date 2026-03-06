# frozen_string_literal: true

class AddDimensionsToSections < ActiveRecord::Migration[8.1]
  def change
    add_column :sections, :width, :integer, null: false, default: 800
    add_column :sections, :height, :integer, null: false, default: 600
  end
end
