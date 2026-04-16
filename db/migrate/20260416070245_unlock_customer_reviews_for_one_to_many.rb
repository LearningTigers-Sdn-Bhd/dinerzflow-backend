class UnlockCustomerReviewsForOneToMany < ActiveRecord::Migration[8.1]
  def change
    remove_index :customer_reviews, :customer_id
    add_index :customer_reviews, :customer_id
    add_index :customer_reviews, [ :customer_id, :completed_at, :created_at ], name: "idx_customer_reviews_customer_and_timestamps"
  end
end
