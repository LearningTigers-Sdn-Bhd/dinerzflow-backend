# frozen_string_literal: true

class User < ApplicationRecord
  has_one :image, as: :imageable, dependent: :destroy
  has_many :user_sessions, dependent: :destroy
  has_many :restaurant_users, dependent: :destroy
  has_many :restaurants, through: :restaurant_users
  has_many :api_keys, dependent: :destroy
  has_many :voucher_redemptions, class_name: "CustomerVoucherRedemption", foreign_key: "redeemer_id", dependent: :nullify

  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable,
         :jwt_authenticatable, jwt_revocation_strategy: Devise::JWT::RevocationStrategies::Null

  # organizer (3) is reserved for a future role with distinct permissions.
  # Currently it behaves identically to member — no extra access is granted.
  # When activating it, add explicit policy branches for organizer? in the relevant policies.
  enum :role, { member: 0, super_admin: 1, admin: 2, organizer: 3 }
end
