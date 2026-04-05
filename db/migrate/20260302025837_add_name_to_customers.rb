# frozen_string_literal: true

class AddNameToCustomers < ActiveRecord::Migration[8.1]
  def up
    add_column :customers, :name, :string

    execute("UPDATE customers SET name = 'Unknown' WHERE name IS NULL")

    change_column_null :customers, :name, false
  end

  def down
    remove_column :customers, :name
  end
end
