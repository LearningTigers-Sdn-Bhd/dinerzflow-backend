# frozen_string_literal: true

module Api
  module V2
    module Pos
      class PaymentProfilesController < BaseController
        before_action :authorize_manager!, only: :update

        # Cashiers only learn whether online payment is on.
        def show
          render_success(data: payload)
        end

        def update
          attributes = params.permit(:enabled, :key_id, :key_secret, :webhook_secret)
          # The secrets are never sent to the browser, so an empty one means "keep it".
          %i[key_secret webhook_secret].each { |name| attributes = attributes.except(name) if attributes[name].blank? }
          profile.update!(attributes)
          render_success(data: payload)
        end

        private

        def profile
          @profile ||= @restaurant.pos_payment_profile || @restaurant.build_pos_payment_profile
        end

        def payload
          status = { enabled: profile.enabled, test_mode: profile.test_mode? }
          return status unless manager?

          status.merge(
            key_id: profile.key_id, has_key_secret: profile.key_secret.present?, has_webhook_secret: profile.webhook_secret.present?,
            webhook_url: (api_v2_public_pos_payment_webhook_url(profile.webhook_token) if profile.persisted?)
          )
        end
      end
    end
  end
end
