# frozen_string_literal: true

class RestaurantUser < ApplicationRecord
  belongs_to :restaurant
  belongs_to :user

  enum :role, { member: 0, admin: 1, owner: 2 }

  validates :user_id, uniqueness: { scope: :restaurant_id }

  before_save :demote_existing_owner, if: :transferring_ownership?

  private

  def transferring_ownership?
    role_changed? && owner?
  end

  def demote_existing_owner
    restaurant.restaurant_users
              .where(role: :owner)
              .where.not(id: id)
              .update_all(role: :admin)
  end
end
