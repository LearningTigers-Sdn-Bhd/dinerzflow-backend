# frozen_string_literal: true

class CustomerSpreadsheetExport < ApplicationRecord
  belongs_to :restaurant

  has_one_attached :file

  validates :filename, presence: true
end
