# frozen_string_literal: true

module Api
  module V1
    module Users
      class ProfileController < BaseController
        def show
          render_success(data: user_payload(current_user))
        end

        private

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
