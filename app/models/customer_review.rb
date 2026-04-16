# frozen_string_literal: true

class CustomerReview < ApplicationRecord
  belongs_to :customer

  validates :star, numericality: { only_integer: true, greater_than_or_equal_to: 1, less_than_or_equal_to: 5 }, allow_nil: true
end
