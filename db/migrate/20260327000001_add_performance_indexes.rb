# frozen_string_literal: true

class AddPerformanceIndexes < ActiveRecord::Migration[8.0]
  def change
    # Speeds up `scope :active` which filters by restaurant_id + active_status + deleted_at
    # Used in every bulk distribution path and webhook context provider.
    add_index :vouchers,
              [ :restaurant_id, :active_status, :deleted_at ],
              name: "index_vouchers_on_active_status_scope"

    # Speeds up date-range queries in AnalyticsService#redemption_trends_stats
    add_index :customer_voucher_redemptions,
              :redeemed_at,
              name: "index_customer_voucher_redemptions_on_redeemed_at"
  end
end
