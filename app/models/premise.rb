class Premise < ApplicationRecord
  has_many :premise_users, dependent: :destroy
  has_many :users, through: :premise_users

  before_validation :assign_public_id, on: :create

  validates :public_id, presence: true, uniqueness: true
  validates :name, presence: true
  validates :slug, presence: true, uniqueness: true

  private

  def assign_public_id
    self.public_id ||= SecureRandom.uuid
  end
end
