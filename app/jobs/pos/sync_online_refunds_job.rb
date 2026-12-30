# frozen_string_literal: true

module Pos
  # Settles refunds whose answer was lost, and finds the ones that failed later at the bank.
  class SyncOnlineRefundsJob < ApplicationJob
    CHECK_AGAIN = 30.minutes

    def perform
      due = PosOnlineRefund.underway.where(created_at: ..1.minute.ago)
        .or(PosOnlineRefund.recorded.where(updated_at: ..CHECK_AGAIN.ago))
      due.includes(:restaurant).find_each do |attempt|
        OnlineRefundService.new(attempt.restaurant).check(attempt)
      rescue StandardError => e
        # One restaurant's wrong keys must not stop the others.
        Rails.logger.error("[Pos::SyncOnlineRefundsJob] #{attempt.public_id}: #{e.class}: #{e.message}")
      end
    end
  end
end
