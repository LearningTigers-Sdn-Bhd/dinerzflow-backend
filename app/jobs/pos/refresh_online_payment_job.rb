# frozen_string_literal: true

module Pos
  class RefreshOnlinePaymentJob < ApplicationJob
    retry_on GatewayClient::Unreachable, wait: :polynomially_longer, attempts: 8

    def perform(online)
      OnlinePaymentService.new(online.restaurant).refresh(online)
    end
  end
end
