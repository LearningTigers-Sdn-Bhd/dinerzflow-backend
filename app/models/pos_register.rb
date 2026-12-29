# frozen_string_literal: true

# A till. Each one has its own cash drawer and shift.
class PosRegister < ApplicationRecord
  DEFAULT_NAME = "Till 1"

  belongs_to :restaurant
  has_many :pos_shifts, dependent: :restrict_with_error

  validates :name, presence: true, uniqueness: { scope: :restaurant_id }
end
