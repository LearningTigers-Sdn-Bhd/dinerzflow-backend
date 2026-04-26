# frozen_string_literal: true

module Api
  module V2
    module Users
      class MeController < Api::V2::BaseController
        def show
          render_user(current_user)
        end

        def update
          # Handle profile image purge if explicitly requested
          if params[:image] == ""
            current_user.image.purge
          elsif params[:image].is_a?(ActionDispatch::Http::UploadedFile)
            current_user.image.attach(params[:image])
          end

          # Update other attributes if provided
          if current_user.update(user_params)
            render_user(current_user)
          else
            render_error(errors: current_user.errors)
          end
        end

        private

        def user_params
          p = params.key?(:user) ? params.require(:user) : params
          p.permit(:name, :email, :phone_number)
        end

        def render_user(user)
          # Pass base_url to serializer for image_url construction
          user_data = Api::V2::Users::UserSerializer.new(user, params: { base_url: request.base_url }).serializable_hash
          render_success(data: user_data)
        end
      end
    end
  end
end
