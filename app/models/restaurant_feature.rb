# frozen_string_literal: true

class RestaurantFeature < ApplicationRecord
  belongs_to :restaurant

  enum :feature, {
    table_reservation: 0,
    surprise_mechanics: 1
  }

  validates :feature, presence: true, uniqueness: { scope: :restaurant_id }
end
