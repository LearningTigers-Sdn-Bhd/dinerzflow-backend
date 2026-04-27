# frozen_string_literal: true

module Api
  module V2
    module Users
      class UserSessionsController < Api::V2::BaseController
        def index
          sessions = current_user.user_sessions.order(last_active_at: :desc)
          # We can pass metadata or use attributes to mark current session
          render_success(data: Api::V2::Users::UserSessionSerializer.new(sessions).serializable_hash)
        end

        def destroy
          session = current_user.user_sessions.find(params[:id])
          session.destroy
          render_success(data: { id: params[:id], revoked: true })
        end
      end
    end
  end
end
