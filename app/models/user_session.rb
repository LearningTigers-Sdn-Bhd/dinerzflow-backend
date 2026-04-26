# frozen_string_literal: true

class UserSession < ApplicationRecord
  belongs_to :user

  validates :token, presence: true, uniqueness: true
  validates :expires_at, presence: true

  before_validation :generate_token, on: :create
  before_validation :set_expiration, on: :create

  scope :active, -> { where("expires_at > ?", Time.current) }

  def expired?
    expires_at < Time.current
  end

  def slide_expiration!
    update_columns(
      expires_at: 30.days.from_now,
      last_active_at: Time.current
    )
  end

  private

  def generate_token
    self.token = SecureRandom.hex(32) if token.blank?
  end

  def set_expiration
    self.expires_at = 30.days.from_now if expires_at.blank?
    self.last_active_at = Time.current if last_active_at.blank?
  end
end
