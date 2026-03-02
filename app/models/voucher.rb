# frozen_string_literal: true

class Voucher < ApplicationRecord
  include Discardable

  belongs_to :restaurant
  has_many :images, as: :imageable, dependent: :destroy

  enum :voucher_type, { percentage: 0, fixed: 1, free_items: 2 }

  validates :name, presence: true
  validates :public_id, presence: true, uniqueness: true, on: :update
  validates :code, presence: true, uniqueness: { scope: :restaurant_id }
  validates :voucher_type, presence: true
  validates :max_redemption, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 1 }
  validates :value, numericality: { greater_than_or_equal_to: 0 }, if: -> { percentage? || fixed? }

  scope :active, -> { kept.where(active_status: true) }

end
