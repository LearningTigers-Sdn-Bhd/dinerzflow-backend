# frozen_string_literal: true

class AddBirthDateToCustomers < ActiveRecord::Migration[8.1]
  def change
    add_column :customers, :birth_date, :date
  end
end
