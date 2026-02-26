class RestaurantUser < ApplicationRecord
  belongs_to :restaurant
  belongs_to :user

  enum :role, { member: 0, admin: 1, owner: 2 }

  validates :user_id, uniqueness: { scope: :restaurant_id }
end
