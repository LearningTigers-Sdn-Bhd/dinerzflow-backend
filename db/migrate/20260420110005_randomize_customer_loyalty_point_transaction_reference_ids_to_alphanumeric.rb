# frozen_string_literal: true

class RandomizeCustomerLoyaltyPointTransactionReferenceIdsToAlphanumeric < ActiveRecord::Migration[8.0]
  REFERENCE_ID_LENGTH = 10
  REFERENCE_ID_ALPHABET = [ ("A".."Z"), ("0".."9") ].flat_map(&:to_a).freeze

  class MigrationCustomerLoyaltyPointTransaction < ApplicationRecord
    self.table_name = "customer_loyalty_point_transactions"
  end

  def up
    say_with_time "Randomizing customer loyalty point transaction reference ids to alphanumeric" do
      MigrationCustomerLoyaltyPointTransaction.find_each do |transaction|
        transaction.update_columns(reference_id: unique_reference_id)
      end
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Cannot safely restore previous customer loyalty transaction reference ids"
  end

  private

  def unique_reference_id
    loop do
      candidate = "ref-#{Array.new(REFERENCE_ID_LENGTH) { REFERENCE_ID_ALPHABET.sample(random: SecureRandom) }.join}"
      break candidate unless MigrationCustomerLoyaltyPointTransaction.exists?(reference_id: candidate)
    end
  end
end
