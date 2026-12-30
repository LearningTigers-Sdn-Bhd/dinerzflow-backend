# frozen_string_literal: true

# Each step runs on its own, so tills can keep selling meanwhile. The new columns stay nullable in the database,
# because the previous release may still write orders while this one starts.
class AddMembersAndDailyNumbersToPosOrders < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def up
    add_column :pos_orders, :points_earned, :integer, null: false, default: 0, if_not_exists: true
    add_column :pos_orders, :business_date, :date, if_not_exists: true
    add_column :pos_orders, :daily_number, :integer, if_not_exists: true

    # Refunds take points back from this column, so older voucher sales need it too.
    execute <<~SQL.squish
      UPDATE pos_orders SET points_earned = GREATEST(FLOOR(redemptions.final_transaction_amount), 0)
      FROM customer_voucher_redemptions redemptions
      WHERE redemptions.id = pos_orders.voucher_redemption_id AND redemptions.final_transaction_amount IS NOT NULL
    SQL
    # The same day as OrderService.create: the clock of the restaurant, and a day that starts at 4 in the morning.
    # One restaurant at a time, so no till waits long. Rails also takes names such as "Kuala Lumpur", which Postgres does not know.
    select_rows("SELECT id, timezone FROM restaurants WHERE id IN (SELECT restaurant_id FROM pos_orders)").each do |id, timezone|
      zone = quote((ActiveSupport::TimeZone[timezone] || ActiveSupport::TimeZone["UTC"]).tzinfo.name)
      execute <<~SQL.squish
        UPDATE pos_orders SET business_date = numbered.day, daily_number = numbered.position
        FROM (
          SELECT id, day, ROW_NUMBER() OVER (PARTITION BY day ORDER BY number) AS position
          FROM (
            SELECT id, number, (created_at AT TIME ZONE 'UTC' AT TIME ZONE #{zone} - INTERVAL '4 hours')::date AS day
            FROM pos_orders WHERE restaurant_id = #{id.to_i}
          ) days
        ) numbered
        WHERE numbered.id = pos_orders.id
      SQL
    end

    add_index :pos_orders, [ :restaurant_id, :business_date, :daily_number ], unique: true,
      name: "index_pos_orders_on_daily_number", algorithm: :concurrently, if_not_exists: true
  end

  def down
    remove_index :pos_orders, name: "index_pos_orders_on_daily_number"
    remove_columns :pos_orders, :points_earned, :business_date, :daily_number
  end
end
