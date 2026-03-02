# frozen_string_literal: true

module Api
  module V1
    module Users
      class RefreshController < ApplicationController
        include ApiResponders

        def create
          refresh_token = params[:refresh_token]
          session = UserSession.active.find_by(token: refresh_token)

          if session
            # Update session metadata
            session.update(
              last_active_at: Time.current,
              ip_address: request.remote_ip,
              user_agent: request.user_agent
            )

            # Manually trigger Devise-JWT to generate a new token
            # Warden-JWT-Auth uses the response headers to dispatch the token
            # We use sign_in to make warden aware of the user
            user = session.user
            sign_in(user)

            render_success(
              message: "Token refreshed successfully.",
              data: {
                refresh_token: session.token # We could rotate this too if desired
              }
            )
          else
            render_error(
              message: "Invalid or expired refresh token.",
              status: :unauthorized
            )
          end
        end
      end
    end
  end
end
