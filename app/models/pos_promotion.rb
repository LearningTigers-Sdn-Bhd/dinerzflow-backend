# frozen_string_literal: true

# A price cut that turns itself on and off, such as a happy hour.
class PosPromotion < ApplicationRecord
  include PosHours

  belongs_to :restaurant
  belongs_to :pos_category, optional: true

  validates :name, presence: true, length: { maximum: 60 }
  validates :percent_off, numericality: { greater_than: 0, less_than_or_equal_to: 100 }
  validates :days, presence: true
  validate :days_are_weekdays
  validate :dates_are_in_order
  validate :category_belongs_to_restaurant

  def on?(now)
    day = window_day(now)
    enabled && day.present? && days.include?(day.wday) &&
      (valid_from.nil? || day >= valid_from) && (valid_until.nil? || day <= valid_until)
  end

  private

  def days_are_weekdays
    errors.add(:days, "must be 0 to 6") unless days.all? { |day| day.to_i.between?(0, 6) }
  end

  def dates_are_in_order
    errors.add(:valid_until, "must not be before the first day") if valid_from && valid_until && valid_until < valid_from
  end

  def category_belongs_to_restaurant
    errors.add(:pos_category, "must belong to the same restaurant") if pos_category && pos_category.restaurant_id != restaurant_id
  end
end
