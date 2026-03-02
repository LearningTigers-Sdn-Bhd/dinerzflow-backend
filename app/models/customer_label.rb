# frozen_string_literal: true

class CustomerLabel < ApplicationRecord
  belongs_to :custom_label
  belongs_to :customer

  validates :custom_label_id, uniqueness: { scope: :customer_id }
  validate :custom_label_belongs_to_same_restaurant

  private

  def custom_label_belongs_to_same_restaurant
    return unless custom_label && customer

    unless custom_label.restaurant_id == customer.restaurant_id
      errors.add(:custom_label, "does not belong to the same restaurant as the customer")
    end
  end
end
