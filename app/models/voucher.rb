class Voucher < ApplicationRecord
  belongs_to :restaurant
  has_many :images, as: :imageable, dependent: :destroy

  enum :voucher_type, { percentage: 0, fixed: 1, free_items: 2 }

  before_validation :assign_public_id, on: :create

  validates :name, presence: true
  validates :public_id, presence: true, uniqueness: true, on: :update
  validates :code, presence: true, uniqueness: { scope: :restaurant_id }
  validates :voucher_type, presence: true
  validates :max_redemption, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 1 }
  validates :value, numericality: { greater_than_or_equal_to: 0 }, if: -> { percentage? || fixed? }
  
  scope :active, -> { where(active_status: true, deleted_at: nil) }
  scope :archived, -> { where.not(deleted_at: nil) }
  scope :not_archived, -> { where(deleted_at: nil) }

  def archived?
    deleted_at.present?
  end

  private

  def assign_public_id
    self.public_id ||= SecureRandom.uuid
  end
end
