# frozen_string_literal: true

require "csv"

module Customers
  class ExportService
    BASE_COLUMNS = [ "Created At", "Updated At", "Name", "Email", "Phone", "Gender", "Age", "Birth Date" ].freeze

    def initialize(customers, custom_labels)
      @customers = customers.includes(customer_labels: :custom_label)
      @custom_labels = custom_labels
    end

    def generate_csv
      CSV.generate(headers: true) do |csv|
        csv << headers
        @customers.each do |customer|
          csv << customer_row(customer)
        end
      end
    end

    def generate_xlsx
      p = Axlsx::Package.new
      p.workbook.add_worksheet(name: "Customers") do |sheet|
        sheet.add_row headers
        @customers.each do |customer|
          sheet.add_row customer_row(customer), types: xlsx_types
        end
      end
      p.to_stream.read
    end

    private

    def headers
      BASE_COLUMNS + @custom_labels.map(&:label)
    end

    def customer_row(customer)
      # Pre-map customer labels by their custom_label_id for fast lookup
      label_values = customer.customer_labels.each_with_object({}) do |cl, hash|
        hash[cl.custom_label_id] = cl.value
      end

      base_data = [
        customer.created_at.strftime("%Y-%m-%d %H:%M:%S"),
        customer.updated_at.strftime("%Y-%m-%d %H:%M:%S"),
        customer.name,
        customer.email,
        customer.phone,
        customer.gender,
        customer.age,
        customer.birth_date
      ]

      dynamic_data = @custom_labels.map { |cl| label_values[cl.id] }

      base_data + dynamic_data
    end

    def xlsx_types
      [ :string, :string, :string, :string, :string, :string, :integer, :date ] + Array.new(@custom_labels.size, :string)
    end
  end
end
