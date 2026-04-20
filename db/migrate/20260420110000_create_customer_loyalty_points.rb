# frozen_string_literal: true

class CreateCustomerLoyaltyPoints < ActiveRecord::Migration[8.1]
  def change
    create_table :customer_loyalty_points do |t|
      t.references :customer, null: false, foreign_key: true, index: { unique: true }
      t.integer :current_points, null: false, default: 0
      t.integer :lifetime_earned_points, null: false, default: 0
      t.integer :lifetime_redeemed_points, null: false, default: 0
      t.integer :lifetime_expired_points, null: false, default: 0

      t.timestamps
    end
  end
end
