# frozen_string_literal: true

class RandomizeCustomerLoyaltyPointTransactionReferenceIds < ActiveRecord::Migration[8.0]
  class MigrationCustomerLoyaltyPointTransaction < ApplicationRecord
    self.table_name = "customer_loyalty_point_transactions"
  end

  def up
    say_with_time "Randomizing customer loyalty point transaction reference ids" do
      MigrationCustomerLoyaltyPointTransaction.find_each do |transaction|
        transaction.update_columns(reference_id: unique_reference_id)
      end
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Cannot safely restore previous randomized reference ids"
  end

  private

  def unique_reference_id
    loop do
      candidate = format("ref-%010d", SecureRandom.random_number(10**10))
      break candidate unless MigrationCustomerLoyaltyPointTransaction.exists?(reference_id: candidate)
    end
  end
end
