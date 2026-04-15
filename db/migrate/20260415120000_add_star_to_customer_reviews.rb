class AddStarToCustomerReviews < ActiveRecord::Migration[8.1]
  def change
    add_column :customer_reviews, :star, :integer
    add_check_constraint :customer_reviews, "star IS NULL OR (star BETWEEN 1 AND 5)", name: "customer_reviews_star_range"
  end
end
