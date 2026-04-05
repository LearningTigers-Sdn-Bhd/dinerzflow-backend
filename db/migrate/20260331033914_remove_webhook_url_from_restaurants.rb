# frozen_string_literal: true

class RemoveWebhookUrlFromRestaurants < ActiveRecord::Migration[8.1]
  def change
    remove_column :restaurants, :webhook_url, :string
  end
end
