# frozen_string_literal: true

module Pos
  # Runs every few minutes: LHDN checks documents in the background, and a send can fail halfway.
  class SyncEinvoicesJob < ApplicationJob
    def perform
      PosEinvoiceProfile.where(enabled: true).includes(:restaurant).find_each do |profile|
        service = Einvoicing::Service.new(profile.restaurant)
        service.issue_refund_notes
        profile.restaurant.pos_einvoices.where(status: [ :pending, :submitted ], created_at: ..2.minutes.ago).find_each do |einvoice|
          einvoice.submitted_at.nil? ? service.send_to_lhdn(einvoice) : service.refresh(einvoice)
        end
      rescue StandardError => e
        # One restaurant's bad data must not stop the others.
        Rails.logger.error("[Pos::SyncEinvoicesJob] restaurant #{profile.restaurant_id}: #{e.class}: #{e.message}")
      end
    end
  end
end
