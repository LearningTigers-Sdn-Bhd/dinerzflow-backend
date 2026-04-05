# frozen_string_literal: true

class CreateOutboundWebhooks < ActiveRecord::Migration[8.1]
  def change
    create_table :outbound_webhooks do |t|
      t.references :restaurant, null: false, foreign_key: true
      t.integer :feature
      t.string :webhook_url

      t.timestamps
    end
  end
end
