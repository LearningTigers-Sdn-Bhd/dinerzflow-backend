# frozen_string_literal: true

class AddIsCompletedReviewToCustomers < ActiveRecord::Migration[8.0]
  def change
    add_column :customers, :is_completed_review, :boolean, default: false, null: false
  end
end
