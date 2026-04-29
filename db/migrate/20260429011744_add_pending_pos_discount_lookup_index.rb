class AddPendingPosDiscountLookupIndex < ActiveRecord::Migration[8.1]
  def change
    add_index :customer_vouchers,
              "(pos_metadata->>'loyverse_discount_id')",
              name: "index_customer_vouchers_on_loyverse_discount_id_pending",
              where: "lifecycle_state = 'pending_pos'"
  end
end
