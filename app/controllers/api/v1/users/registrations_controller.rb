# frozen_string_literal: true

module Api
  module V1
    module Users
      class RegistrationsController < Devise::RegistrationsController
        include ApiResponders
        respond_to :json

        private

        def respond_with(resource, _options = {})
          if resource.persisted?
            session = create_user_session(resource)
            render_success(
              message: "Signed up successfully.",
              data: user_payload(resource).merge(refresh_token: session.token),
              status: :created
            )
          else
            render_error(
              message: "Registration failed.",
              errors: resource.errors.full_messages,
              status: :unprocessable_content
            )
          end
        end

        def sign_up_params
          params.require(:user).permit(:email, :password, :password_confirmation, :name, :phone_number)
        end

        def account_update_params
          params.require(:user).permit(:email, :password, :password_confirmation, :current_password, :name, :phone_number)
        end

        private

        def create_user_session(user)
          user.user_sessions.create!(
            ip_address: request.remote_ip,
            user_agent: request.user_agent
          )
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
