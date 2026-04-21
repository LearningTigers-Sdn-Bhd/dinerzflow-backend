# frozen_string_literal: true

require "rails_helper"
require "tempfile"

RSpec.describe "Customers spreadsheet import/export", type: :service do
  UploadedSpreadsheet = Struct.new(:path, :original_filename, :content_type)

  let(:restaurant) { create(:restaurant) }
  let!(:custom_label) { create(:custom_label, restaurant: restaurant, label: "Favorite Food") }
  let!(:customer) do
    create(
      :customer,
      restaurant: restaurant,
      name: "Alice Example",
      email: "alice@example.com",
      phone: "+60123456789",
      gender: "female",
      age: 29,
      birth_date: Date.new(1995, 1, 15)
    )
  end
  let!(:customer_label) do
    create(:customer_label, customer: customer, custom_label: custom_label, value: "=2+2")
  end

  describe Customers::ExportService do
    it "exports xlsx data that the import service can parse back" do
      fresh_restaurant = restaurant.reload
      data = described_class.new(fresh_restaurant.customers, fresh_restaurant.custom_labels).generate_xlsx

      Tempfile.create([ "customers-export", ".xlsx" ]) do |file|
        file.binmode
        file.write(data)
        file.rewind

        uploaded_file = UploadedSpreadsheet.new(
          file.path,
          "customers-export.xlsx",
          "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
        )

        parsed_rows = Customers::ImportService.new(fresh_restaurant).parse(uploaded_file)
        row = parsed_rows.first

        expect(parsed_rows.size).to eq(1)
        expect(row).to include(
          "Name" => "Alice Example",
          "Email" => "alice@example.com",
          "Phone" => "+60123456789",
          "Gender" => "female",
          "Age" => 29,
          "Favorite Food" => "=2+2"
        )
      end
    end
  end
end
