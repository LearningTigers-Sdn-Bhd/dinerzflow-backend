# frozen_string_literal: true

class RestaurantRecommendation < ApplicationRecord
  include ImageTokenable

  belongs_to :restaurant
  has_one :image, as: :imageable, dependent: :destroy
  has_one_attached :document

  enum :media_type, { image: 0, pdf: 1 }

  before_create :set_public_id

  validates :name, presence: true, length: { maximum: 255 }
  validates :media_type, presence: true

  scope :ordered, -> { order(created_at: :desc) }

  private

  def set_public_id
    self.public_id = SecureRandom.uuid
  end
end
