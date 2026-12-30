# frozen_string_literal: true

module Pos
  # A bill that closed another way must not be paid online as well.
  class CancelOnlinePaymentsJob < ApplicationJob
    def perform(order)
      OnlinePaymentService.new(order.restaurant).cancel_waiting(order)
    end
  end
end
