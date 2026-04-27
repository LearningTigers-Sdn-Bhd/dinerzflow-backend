# frozen_string_literal: true

class Voucher < ApplicationRecord
  include Discardable
  include V2::LifecycleManagement
  include V2::PublicIdGenerator

  belongs_to :restaurant
  has_one_attached :image
  has_many :customer_vouchers, dependent: :destroy
  has_many :customers, through: :customer_vouchers

  enum :voucher_type, { percentage: 0, fixed: 1, free_items: 2 }

  scope :active, -> { lifecycle_active.kept }

  before_validation :upcase_code

  validates :name, presence: true
  validates :public_id, presence: true, uniqueness: true, on: :update
  validates :code, presence: true, uniqueness: { scope: :restaurant_id }
  validates :voucher_type, presence: true
  validates :max_redemption, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 1 }
  validates :value, numericality: { greater_than_or_equal_to: 0 }, if: -> { percentage? || fixed? }

  def active_status
    active?
  end

  def active_status=(value)
    self.lifecycle_state = value ? "active" : "archived"
  end

  private

  def upcase_code
    self.code = code.upcase if code.present?
  end
end
