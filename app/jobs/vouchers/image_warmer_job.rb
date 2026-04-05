# frozen_string_literal: true

require "net/http"

module Vouchers
  class ImageWarmerJob < ApplicationJob
    queue_as :low # Low priority as it's just a cache pre-warm

    def perform(customer_voucher_public_id)
      frontend_url = ENV["FRONTEND_URL"]
      return if frontend_url.blank?

      # Construct the public image URL
      # FRONTEND_URL could be "https://app.dinerzflow.com"
      # Endpoint is "/api/image/vouchers/{public_id}"
      uri = URI.parse("#{frontend_url.chomp("/")}/api/image/vouchers/#{customer_voucher_public_id}")

      begin
        # A simple GET request triggers the Frontend's logic:
        # Check Cache -> MISS -> Generate & Save
        Net::HTTP.get_response(uri)
      rescue StandardError => e
        # Silently fail, it's just a cache warm
        Rails.logger.warn("[ImageWarmerJob] Failed to warm cache for #{customer_voucher_public_id}: #{e.message}")
      end
    end
  end
end
