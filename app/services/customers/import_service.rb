# frozen_string_literal: true

require "csv"

module Customers
  class ImportService
    def initialize(restaurant)
      @restaurant = restaurant
      @custom_labels = restaurant.custom_labels.to_a
    end

    def parse(file)
      Rails.logger.info("Parsing import file: #{file.original_filename}, content_type: #{file.content_type}")
      if file.content_type == "text/csv" || file.original_filename.end_with?(".csv")
        # Ensure encoding is UTF-8 to handle non-ASCII characters
        content = file.read.force_encoding("UTF-8")
        # Remove BOM if present
        content = content.sub("\xEF\xBB\xBF", "")
        data = CSV.parse(content, headers: true).map(&:to_h)
        Rails.logger.info("Parsed CSV data: #{data.length} rows")
        data
      else
        extension = File.extname(file.original_filename).downcase.delete(".")
        xlsx = Roo::Spreadsheet.open(file.path, extension: extension)
        sheet = xlsx.sheet(0)
        headers = sheet.row(1)
        data = (2..sheet.last_row).map do |i|
          Hash[headers.zip(sheet.row(i))]
        end
        Rails.logger.info("Parsed XLSX data: #{data.length} rows")
        data
      end
    rescue StandardError => e
      Rails.logger.error("Failed to parse import file: #{e.message}")
      Rails.logger.error(e.backtrace.join("\n"))
      []
    end

    def validate(data)
      result = { new: [], modify: [], no_change: [] }

      data.each_with_index do |row, index|
        # Normalize keys and values
        row = row.transform_keys { |k| k.to_s.strip.downcase }
        row = row.transform_values { |v| v.to_s.strip.presence }

        email = row["email"]
        phone = row["phone"]

        customer = find_customer(email, phone)

        if customer.nil?
          result[:new] << { index: index, data: map_row_to_standard(row) }
        else
          row_standard = map_row_to_standard(row)
          diff = calculate_diff(customer, row_standard)
          if diff.any?
            result[:modify] << {
              index: index,
              id: customer.public_id,
              current_name: customer.name,
              data: row_standard,
              diff: diff
            }
          else
            result[:no_change] << { index: index, id: customer.public_id, data: row_standard }
          end
        end
      end

      result
    end

    private

    def map_row_to_standard(row)
      # Map case-insensitive keys back to Standard Title Case keys for the rest of the system
      standard_row = {}

      standard_mapping = {
        "name" => "Name",
        "email" => "Email",
        "phone" => "Phone",
        "gender" => "Gender",
        "age" => "Age",
        "birth date" => "Birth Date"
      }

      standard_mapping.each do |lower, standard|
        standard_row[standard] = row[lower]
      end

      # Custom labels (case-insensitive)
      @custom_labels.each do |cl|
        standard_row[cl.label] = row[cl.label.downcase]
      end

      standard_row
    end

    def find_customer(email, phone)
      customer = nil
      customer = @restaurant.customers.find_by(email: email) if email.present?
      customer ||= @restaurant.customers.find_by(phone: phone) if phone.present?
      customer
    end

    def calculate_diff(customer, row)
      diff = {}

      # Base fields
      mapping = {
        "Name" => :name,
        "Email" => :email,
        "Phone" => :phone,
        "Gender" => :gender,
        "Age" => :age,
        "Birth Date" => :birth_date
      }

      mapping.each do |label, attr|
        new_val = row[label]
        old_val = customer.send(attr).to_s.presence

        # Normalize gender to lowercase
        if attr == :gender && new_val.present?
          new_val = new_val.downcase
        end

        # Special handling for age (numeric comparison)
        if attr == :age
          new_val = new_val.to_i if new_val.present?
          old_val = old_val.to_i if old_val.present?
        end

        if new_val != old_val
          diff[label] = { old: old_val, new: new_val }
        end
      end

      # Custom labels
      @custom_labels.each do |cl|
        label_name = cl.label
        new_val = row[label_name]

        customer_label = customer.customer_labels.find { |l| l.custom_label_id == cl.id }
        old_val = customer_label&.value.to_s.presence

        if new_val != old_val
          diff[label_name] = { old: old_val, new: new_val }
        end
      end

      diff
    end
  end
end
