# frozen_string_literal: true

class Section < ApplicationRecord
  belongs_to :restaurant
  has_many :tables, dependent: :destroy

  validates :name, presence: true
  validates :public_id, presence: true, uniqueness: true, on: :update
  validates :width, :height, numericality: { greater_than: 0 }
end
