# frozen_string_literal: true

module Api
  module V1
    module Users
      class SessionsController < Devise::SessionsController
        include ApiResponders
        respond_to :json

        private

        def respond_with(resource, _options = {})
          if resource.persisted?
            session = create_user_session(resource)
            render_success(
              message: "Signed in successfully.",
              data: user_payload(resource).merge(refresh_token: session.token)
            )
          else
            render_error(
              message: "Invalid Email or password.",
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
                      # Fallback to the most recent session from this IP/UA if token is missing
                      user.user_sessions.where(ip_address: request.remote_ip, user_agent: request.user_agent)
                          .order(last_active_at: :desc).first
          end

          session&.destroy
        end

        def user_payload(user)
          {
            id: user.id,
            email: user.email,
            name: user.name,
            role: user.role,
            image_url: user.image.attached? ? Rails.application.routes.url_helpers.url_for(user.image) : nil
          }
        end
      end
    end
  end
end
