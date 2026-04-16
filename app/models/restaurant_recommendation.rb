# frozen_string_literal: true

class RestaurantRecommendation < ApplicationRecord
  include ImageTokenable

  belongs_to :restaurant
  has_one :image, as: :imageable, dependent: :destroy
  has_one_attached :document

  enum :media_type, { image: 0, pdf: 1 }

  before_validation :assign_send_order, on: :create
  before_create :set_public_id

  validates :name, presence: true, length: { maximum: 255 }
  validates :media_type, presence: true
  validates :send_order,
    presence: true,
    numericality: { only_integer: true, greater_than: 0 },
    uniqueness: { scope: :restaurant_id }

  scope :ordered, -> { order(send_order: :asc, id: :asc) }

  private

  def assign_send_order
    return if send_order.present? || restaurant.blank?

    self.send_order = restaurant.with_lock do
      (restaurant.restaurant_recommendations.maximum(:send_order) || 0) + 1
    end
  end

  def set_public_id
    self.public_id = SecureRandom.uuid
  end
end
