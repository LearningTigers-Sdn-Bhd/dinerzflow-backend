# frozen_string_literal: true

require "csv"

module Pos
  # Adds and updates dishes from a CSV file. Any bad row stops the whole file, so a menu is never half changed.
  class MenuImportService
    MAX_ROWS = 2_000
    MAX_ERRORS = 10
    REQUIRED = %w[category name price].freeze

    def initialize(restaurant)
      @restaurant = restaurant
    end

    def call(csv)
      rows = parse(csv)
      created = updated = 0
      errors = []

      PosItem.transaction do
        rows.each.with_index(2) do |row, number|
          import(row) ? created += 1 : updated += 1
        rescue ActiveRecord::RecordInvalid => e
          errors << "Row #{number}: #{e.record.errors.full_messages.to_sentence}"
        end
        raise Error, "Nothing was imported. #{errors.first(MAX_ERRORS).join(". ")}." if errors.any?
      end
      { created: created, updated: updated }
    end

    private

    def parse(csv)
      text = csv.to_s.dup.force_encoding(Encoding::UTF_8).delete_prefix("\uFEFF")
      raise Error, "Save the file as CSV UTF-8 and try again." unless text.valid_encoding?

      table = CSV.parse(text, headers: true, header_converters: ->(header) { header.to_s.strip.downcase })
      missing = REQUIRED - table.headers.compact
      raise Error, "The file needs these columns: #{missing.map(&:capitalize).to_sentence}." if missing.any?

      rows = table.map(&:to_h).reject { |row| row.values.all?(&:blank?) }
      raise Error, "The file has no dishes." if rows.empty?
      raise Error, "Import at most #{MAX_ROWS} dishes at a time." if rows.size > MAX_ROWS

      rows
    rescue CSV::MalformedCSVError
      raise Error, "This file is not a valid CSV file."
    end

    # True for a new dish. Columns that are not in the file are left as they are.
    def import(row)
      category = @restaurant.pos_categories.find_by("LOWER(name) = LOWER(?)", text(row["category"])) ||
        @restaurant.pos_categories.new(name: text(row["category"]), position: @restaurant.pos_categories.maximum(:position).to_i + 1)
      category.station = text(row["station"]) if row.key?("station")
      category.save!

      item = find_item(category, text(row["name"])) || @restaurant.pos_items.new
      is_new = item.new_record?
      item.assign_attributes(name: text(row["name"]), price: row["price"].to_s.sub(/\A\s*RM\s*/i, "").delete(","), pos_category: category)
      item.is_available = !text(row["available"]).match?(/\A(no|false|0)\z/i) if row.key?("available")
      { "ms" => "name (malay)", "zh" => "name (chinese)" }.each do |language, column|
        item.translations = item.translations.merge(language => text(row[column])).compact_blank if row.key?(column)
      end
      item.save!
      is_new
    end

    def find_item(category, name)
      same_name = @restaurant.pos_items.where("LOWER(name) = LOWER(?)", name)
      (same_name.find_by(pos_category: category) if category.persisted?) || (same_name.first if same_name.one?)
    end

    # Our own export puts ' before a name that Excel would run as a formula.
    def text(value)
      value.to_s.squish.sub(/\A'(?=[=+\-@])/, "")
    end
  end
end
