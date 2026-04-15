class RemoveIsCompletedReviewFromCustomers < ActiveRecord::Migration[8.1]
  def change
    remove_column :customers, :is_completed_review, :boolean
  end
end
