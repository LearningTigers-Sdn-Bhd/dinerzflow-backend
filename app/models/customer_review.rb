# frozen_string_literal: true

class CustomerReview < ApplicationRecord
  belongs_to :customer

  validates :customer_id, uniqueness: true
end
