# frozen_string_literal: true

module Api
  module V2
    module Users
      class RegistrationsController < Devise::RegistrationsController
        include Api::V2::StandardResponders
        respond_to :json

        private

        def respond_with(resource, _options = {})
          if resource.persisted?
            session = create_user_session(resource)
            user_data = Api::V2::Users::UserSerializer.new(resource).serializable_hash
            render_success(
              data: user_data.merge(refresh_token: session.token),
              status: :created
            )
          else
            render_error(
              message: "Registration failed.",
              errors: resource.errors,
              status: :unprocessable_content
            )
          end
        end

        def sign_up_params
          p = params.key?(:user) ? params.require(:user) : params
          p.permit(:email, :password, :password_confirmation, :name, :phone_number)
        end

        def account_update_params
          p = params.key?(:user) ? params.require(:user) : params
          p.permit(:email, :password, :password_confirmation, :current_password, :name, :phone_number)
        end

        private

        def create_user_session(user)
          user.user_sessions.create!(
            ip_address: request.remote_ip,
            user_agent: request.user_agent
          )
        end
      end
    end
  end
end
