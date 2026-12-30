# frozen_string_literal: true

class PosSupplier < ApplicationRecord
  belongs_to :restaurant
  has_many :pos_purchase_orders, dependent: :restrict_with_error

  normalizes :name, with: ->(name) { name.squish }
  normalizes :phone, :email, with: ->(value) { value.strip.presence }
  validates :name, presence: true, length: { maximum: 120 }, uniqueness: { scope: :restaurant_id, case_sensitive: false }
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_nil: true
end
