# frozen_string_literal: true

class PosCashMovement < ApplicationRecord
  belongs_to :pos_shift
  belongs_to :user

  enum :kind, { paid_in: 0, paid_out: 1 }, validate: true

  validates :amount, numericality: { greater_than: 0, less_than: 100_000_000 }
  validates :reason, presence: true
end
