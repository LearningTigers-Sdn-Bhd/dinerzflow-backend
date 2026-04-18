# frozen_string_literal: true

module Api
  module V1
    module Users
      class ProfileImagesController < BaseController
        def update
          if params[:image] == ""
            current_user.image.purge
            render_success(message: "Profile image removed successfully.")
          elsif params[:image].is_a?(ActionDispatch::Http::UploadedFile)
            if current_user.image.attach(params[:image])
              render_success(
                message: "Profile image updated successfully.",
                data: { image_url: Rails.application.routes.url_helpers.url_for(current_user.image) }
              )
            else
              render_error(
                message: "Failed to update profile image.",
                errors: current_user.errors.full_messages
              )
            end
          else
            render_error(message: "No valid image provided.", status: :unprocessable_content)
          end
        end
      end
    end
  end
end
