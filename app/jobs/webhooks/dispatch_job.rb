# frozen_string_literal: true

require "net/http"
require "uri"

module Webhooks
  class DispatchJob < ApplicationJob
    queue_as :webhooks

    retry_on StandardError, wait: 5.seconds, attempts: 5

    def perform(webhook_url, action, data)
      uri = URI.parse(webhook_url)
      payload = {
        action: action,
        data: data,
        timestamp: Time.now.utc.iso8601
      }.to_json

      response = Net::HTTP.post(
        uri,
        payload,
        {
          "Content-Type" => "application/json",
          "Accept" => "application/json",
          "User-Agent" => "Dinerzflow-Webhook-Dispatcher/1.0"
        }
      )

      unless response.is_a?(Net::HTTPSuccess)
        Rails.logger.error "[Webhooks::DispatchJob] Failed to dispatch #{action} to #{webhook_url}. Status: #{response.code}, Body: #{response.body}"
        raise "Webhook delivery failed with status #{response.code}"
      end
    end
  end
end
