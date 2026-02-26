class User < ApplicationRecord
  has_one :image, as: :imageable, dependent: :destroy
  has_many :user_sessions, dependent: :destroy
  has_many :restaurant_users, dependent: :destroy
  has_many :restaurants, through: :restaurant_users

  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable,
         :jwt_authenticatable, jwt_revocation_strategy: Devise::JWT::RevocationStrategies::Null

  enum :role, { member: 0, super_admin: 1, admin: 2, organizer: 3 }
end
