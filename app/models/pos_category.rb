# frozen_string_literal: true

class PosCategory < ApplicationRecord
  belongs_to :restaurant
  has_many :pos_items, dependent: :restrict_with_error

  validates :name, presence: true
end
