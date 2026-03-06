# frozen_string_literal: true

class Table < ApplicationRecord
  belongs_to :section
  has_many :reservation_tables, dependent: :destroy
  has_many :reservations, through: :reservation_tables

  enum :shape, { small: 0, long: 1, circle: 2 }

  validates :table_number, presence: true
  validates :capacity, presence: true, numericality: { only_integer: true, greater_than: 0 }
  validates :shape, presence: true
end
