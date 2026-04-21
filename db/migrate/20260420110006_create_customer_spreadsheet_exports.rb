class CreateCustomerSpreadsheetExports < ActiveRecord::Migration[8.1]
  def change
    create_table :customer_spreadsheet_exports do |t|
      t.references :restaurant, null: false, foreign_key: true
      t.string :filename

      t.timestamps
    end
  end
end
