# frozen_string_literal: true

module Pos
  # Runs early each month for the month before.
  class ConsolidateEinvoicesJob < ApplicationJob
    def perform
      PosEinvoiceProfile.where(enabled: true).includes(:restaurant).find_each do |profile|
        month = Time.current.in_time_zone(profile.restaurant.timezone).to_date.prev_month
        Einvoicing::Service.new(profile.restaurant).consolidate(month)
      rescue StandardError => e
        Rails.logger.error("[Pos::ConsolidateEinvoicesJob] restaurant #{profile.restaurant_id}: #{e.class}: #{e.message}")
      end
    end
  end
end
