# frozen_string_literal: true

class PosIngredient < ApplicationRecord
  belongs_to :restaurant
  has_many :pos_recipe_lines, dependent: :restrict_with_error
  has_many :pos_stock_movements, dependent: :delete_all

  validates :name, presence: true, uniqueness: { scope: :restaurant_id }
  validates :unit, presence: true
  validates :low_stock_threshold, numericality: { greater_than_or_equal_to: 0, less_than: 100_000_000 }, allow_nil: true
  validates :unit_cost, numericality: { greater_than_or_equal_to: 0, less_than: 10_000_000 }

  def low?
    low_stock_threshold.present? && stock <= low_stock_threshold
  end
end
