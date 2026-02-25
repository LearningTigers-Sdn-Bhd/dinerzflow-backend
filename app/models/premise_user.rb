class PremiseUser < ApplicationRecord
  belongs_to :premise
  belongs_to :user

  enum :role, { member: 0, admin: 1, owner: 2 }

  validates :user_id, uniqueness: { scope: :premise_id }
end
