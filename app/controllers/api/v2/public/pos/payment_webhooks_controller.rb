# frozen_string_literal: true

module Api
  module V2
    module Public
      module Pos
        # Curlec tells us that a link was paid. The message only makes us ask Curlec, it is not believed by itself.
        class PaymentWebhooksController < Api::V2::Public::BaseController
          def create
            profile = PosPaymentProfile.find_by!(webhook_token: params[:token])
            signature = request.headers["X-Razorpay-Signature"]
            return head :bad_request unless ::Pos::GatewayClient.valid_signature?(request.raw_post, signature, profile.webhook_secret)

            link_id = JSON.parse(request.raw_post).dig("payload", "payment_link", "entity", "id")
            online = profile.restaurant.pos_online_payments.find_by(link_id: link_id) if link_id
            ::Pos::RefreshOnlinePaymentJob.perform_later(online) if online
            head :ok
          end
        end
      end
    end
  end
end
