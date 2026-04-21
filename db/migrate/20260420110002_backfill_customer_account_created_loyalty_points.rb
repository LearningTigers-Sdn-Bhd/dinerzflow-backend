# frozen_string_literal: true

class BackfillCustomerAccountCreatedLoyaltyPoints < ActiveRecord::Migration[8.0]
  ACCOUNT_CREATED_POINTS = 300
  ACCOUNT_CREATED_EVENT = "customer_account_created"

  class MigrationCustomer < ApplicationRecord
    self.table_name = "customers"

    has_one :customer_loyalty_point,
      class_name: "BackfillCustomerAccountCreatedLoyaltyPoints::MigrationCustomerLoyaltyPoint",
      foreign_key: :customer_id,
      dependent: :destroy
    has_many :customer_loyalty_point_transactions,
      class_name: "BackfillCustomerAccountCreatedLoyaltyPoints::MigrationCustomerLoyaltyPointTransaction",
      foreign_key: :customer_id,
      dependent: :destroy
  end

  class MigrationCustomerLoyaltyPoint < ApplicationRecord
    self.table_name = "customer_loyalty_points"

    belongs_to :customer,
      class_name: "BackfillCustomerAccountCreatedLoyaltyPoints::MigrationCustomer",
      foreign_key: :customer_id
  end

  class MigrationCustomerLoyaltyPointTransaction < ApplicationRecord
    self.table_name = "customer_loyalty_point_transactions"

    belongs_to :customer,
      class_name: "BackfillCustomerAccountCreatedLoyaltyPoints::MigrationCustomer",
      foreign_key: :customer_id
  end

  disable_ddl_transaction!

  def up
    say_with_time "Backfilling customer account created loyalty points" do
      MigrationCustomer.find_each do |customer|
        next if account_created_transaction_exists?(customer)

        MigrationCustomer.transaction do
          summary = customer.customer_loyalty_point || customer.create_customer_loyalty_point!(
            current_points: 0,
            lifetime_earned_points: 0,
            lifetime_redeemed_points: 0,
            lifetime_expired_points: 0
          )

          summary.update!(
            current_points: summary.current_points + ACCOUNT_CREATED_POINTS,
            lifetime_earned_points: summary.lifetime_earned_points + ACCOUNT_CREATED_POINTS
          )

          customer.customer_loyalty_point_transactions.create!(
            points: ACCOUNT_CREATED_POINTS,
            transaction_type: "earned",
            note: "Customer account created",
            metadata: {
              "event" => ACCOUNT_CREATED_EVENT,
              "backfilled" => true,
              "migration" => self.class.name
            }
          )
        end
      end
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Cannot safely reverse customer loyalty points backfill"
  end

  private

  def account_created_transaction_exists?(customer)
    customer.customer_loyalty_point_transactions
      .where(transaction_type: "earned")
      .where("metadata ->> 'event' = ?", ACCOUNT_CREATED_EVENT)
      .exists?
  end
end
