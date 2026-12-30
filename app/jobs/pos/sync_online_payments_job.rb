# frozen_string_literal: true

module Pos
  # Finds payments whose webhook never came and whose screen was closed. Links that ran out are checked once more.
  class SyncOnlinePaymentsJob < ApplicationJob
    # A bank can confirm a payment long after we stopped the link.
    LATE_MONEY = 3.days
    CHECK_STOPPED_AGAIN = 1.hour

    def perform
      due = PosOnlinePayment.pending.where(created_at: ..2.minutes.ago).or(
        PosOnlinePayment.where(status: [ :cancelled, :expired ], created_at: LATE_MONEY.ago.., updated_at: ..CHECK_STOPPED_AGAIN.ago)
                        .where.not(link_id: nil)
      )
      due.includes(:restaurant).find_each do |online|
        if online.link_id.nil?
          online.with_lock { online.expired! if online.pending? && online.link_id.nil? }
        else
          was_stopped = !online.pending?
          OnlinePaymentService.new(online.restaurant).refresh(online)
          online.touch if was_stopped
        end
      rescue StandardError => e
        # One restaurant's wrong keys must not stop the others.
        Rails.logger.error("[Pos::SyncOnlinePaymentsJob] #{online.public_id}: #{e.class}: #{e.message}")
      end
    end
  end
end
