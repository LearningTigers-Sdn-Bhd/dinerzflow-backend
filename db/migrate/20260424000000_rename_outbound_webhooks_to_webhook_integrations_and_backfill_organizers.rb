# frozen_string_literal: true

class RenameOutboundWebhooksToWebhookIntegrationsAndBackfillOrganizers < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL.squish
      UPDATE users
      SET role = 0
      WHERE role = 3
    SQL

    rename_table :outbound_webhooks, :webhook_integrations
  end

  def down
    rename_table :webhook_integrations, :outbound_webhooks
  end
end
