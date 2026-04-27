# frozen_string_literal: true

module Api
  module V2
    module Users
      class SessionsController < Devise::SessionsController
        include Api::V2::StandardResponders
        respond_to :json

        prepend_before_action :configure_sign_in_params, only: [ :create ]

        private

        def configure_sign_in_params
          if params[:email].present? && params[:password].present? && params[:user].blank?
            params[:user] = { email: params[:email], password: params[:password] }
            # Some Warden strategies might look at request.params directly
            request.params[:user] = { email: params[:email], password: params[:password] }
          end
        end

        def respond_with(resource, _options = {})
          if resource.persisted?
            session = create_user_session(resource)
            user_data = Api::V2::Users::UserSerializer.new(resource).serializable_hash
            render_success(
              data: user_data.merge(refresh_token: session.token)
            )
          else
            render_error(
              message: "Invalid Email or password.",
              errors: [ { code: "unauthorized", message: "Invalid Email or password." } ],
              status: :unauthorized
            )
          end
        end

        def respond_to_on_destroy(*)
          user = current_user || warden.user(:user) || find_user_from_token
          revoke_session(user) if user
          head :no_content
        end

        private

        def find_user_from_token
          token = request.headers["Authorization"]&.split(" ")&.last
          return nil unless token

          begin
            secret = ENV["SECRET_KEY_BASE"] || Rails.application.credentials.secret_key_base
            payload = JWT.decode(token, secret).first
            User.find(payload["sub"])
          rescue StandardError
            nil
          end
        end

        def create_user_session(user)
          user.user_sessions.create!(
            ip_address: request.remote_ip,
            user_agent: request.user_agent
          )
        end

        def revoke_session(user)
          token = request.headers["X-Refresh-Token"]
          session = if token.present?
            user.user_sessions.find_by(token: token)
          else
            user.user_sessions.where(ip_address: request.remote_ip, user_agent: request.user_agent)
                .order(last_active_at: :desc).first
          end

          session&.destroy
        end
      end
    end
  end
end
