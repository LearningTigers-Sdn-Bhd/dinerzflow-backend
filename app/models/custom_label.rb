# frozen_string_literal: true

class CustomLabel < ApplicationRecord
  include Slugify

  belongs_to :restaurant
  has_many :customer_labels, dependent: :destroy

  validates :label, presence: true
  validates :payload, uniqueness: { scope: :restaurant_id }
  validate :restaurant_custom_labels_limit, on: :create

  slugify :label, target_column: :payload, uniqueness: false

  private

  def restaurant_custom_labels_limit
    return unless restaurant

    if restaurant.custom_labels.size > 10
      errors.add(:base, "A restaurant can have a maximum of 10 custom labels")
    end
  end
end
