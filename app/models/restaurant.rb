class Restaurant < ApplicationRecord
  has_many :restaurant_users, dependent: :destroy
  has_many :users, through: :restaurant_users
  has_many :images, as: :imageable, dependent: :destroy
  has_many :vouchers, dependent: :destroy

  before_validation :assign_public_id, on: :create

  validates :public_id, presence: true, uniqueness: true
  validates :name, presence: true
  validates :slug, presence: true, uniqueness: true

  private

  def assign_public_id
    self.public_id ||= SecureRandom.uuid
  end
end
