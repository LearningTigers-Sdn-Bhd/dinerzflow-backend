# frozen_string_literal: true

module Api
  module V1
    module Users
      class ProfileImagesController < BaseController
        def update
          image = current_user.image || current_user.build_image
          if image.update(image_token: params[:image_token])
            render_success(
              message: "Profile image updated successfully.",
              data: { image_token: image.image_token }
            )
          else
            render_error(
              message: "Failed to update profile image.",
              errors: image.errors.full_messages
            )
          end
        end
      end
    end
  end
end
