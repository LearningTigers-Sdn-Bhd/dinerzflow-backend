# frozen_string_literal: true

FactoryBot.define do
  factory :customer_spreadsheet_export do
    restaurant
    filename { "customers_export_#{Time.current.to_i}.xlsx" }
  end
end
