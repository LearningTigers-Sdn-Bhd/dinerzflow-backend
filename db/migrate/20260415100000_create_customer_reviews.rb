class CreateCustomerReviews < ActiveRecord::Migration[8.1]
  def up
    create_table :customer_reviews do |t|
      t.references :customer, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.text :message
      t.text :proof_img_url
      t.datetime :completed_at, null: false, default: -> { "CURRENT_TIMESTAMP" }

      t.timestamps
    end

    execute <<~SQL
      INSERT INTO customer_reviews (customer_id, completed_at, created_at, updated_at)
      SELECT customers.id, COALESCE(customers.updated_at, customers.created_at, CURRENT_TIMESTAMP), CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
      FROM customers
      WHERE customers.is_completed_review = TRUE
      ON CONFLICT (customer_id) DO NOTHING
    SQL
  end

  def down
    drop_table :customer_reviews
  end
end
