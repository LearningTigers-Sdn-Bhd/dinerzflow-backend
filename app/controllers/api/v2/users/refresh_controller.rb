# frozen_string_literal: true

module Api
  module V2
    module Users
      class RefreshController < Api::V2::BaseController
        skip_before_action :authenticate_request!

        def create
          refresh_token = params[:refresh_token]
          session = UserSession.active.find_by(token: refresh_token)

          if session
            session.slide_expiration!

            user = session.user
            sign_in(user)

            render_success(
              data: {
                refresh_token: session.token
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
