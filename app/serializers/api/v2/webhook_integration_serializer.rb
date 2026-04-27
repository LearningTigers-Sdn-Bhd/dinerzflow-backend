# frozen_string_literal: true

class Api::V2::WebhookIntegrationSerializer < Api::V2::BaseSerializer
  attributes :feature, :webhook_url
end
