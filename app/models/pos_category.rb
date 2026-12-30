# frozen_string_literal: true

class PosCategory < ApplicationRecord
  include PosHours

  belongs_to :restaurant
  has_many :pos_items, dependent: :restrict_with_error

  normalizes :station, with: ->(station) { station.squish.presence }

  validates :name, presence: true
  validates :station, length: { maximum: 40 }

  def on_now?
    window_day(Time.current.in_time_zone(restaurant.timezone)).present?
  end
end
