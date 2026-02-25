module Api
  module V1
    module Users
      class UserSessionsController < ApplicationController
        before_action :authenticate_user!

        def index
          render_success(
            data: current_user.user_sessions.order(last_active_at: :desc).map { |s| session_payload(s) }
          )
        end

        def destroy
          session = current_user.user_sessions.find(params[:id])
          session.destroy
          render_success(message: "Session revoked successfully.")
        end

        private

        def session_payload(session)
          {
            id: session.id,
            ip_address: session.ip_address,
            user_agent: session.user_agent,
            last_active_at: session.last_active_at,
            expires_at: session.expires_at,
            is_current: session.token == request.headers["X-Refresh-Token"]
          }
        end
      end
    end
  end
end
