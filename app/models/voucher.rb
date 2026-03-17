# frozen_string_literal: true

class Voucher < ApplicationRecord
  include Discardable
  include ImageTokenable

  belongs_to :restaurant
  has_one :image, as: :imageable, dependent: :destroy
  has_many :customer_vouchers, dependent: :destroy
  has_many :customers, through: :customer_vouchers

  enum :voucher_type, { percentage: 0, fixed: 1, free_items: 2 }

  before_validation :upcase_code

  validates :name, presence: true
  validates :public_id, presence: true, uniqueness: true, on: :update
  validates :code, presence: true, uniqueness: { scope: :restaurant_id }
  validates :voucher_type, presence: true
  validates :max_redemption, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 1 }
  validates :value, numericality: { greater_than_or_equal_to: 0 }, if: -> { percentage? || fixed? }

  scope :active, -> { kept.where(active_status: true) }

  private

  def upcase_code
    self.code = code.upcase if code.present?
  end
end
