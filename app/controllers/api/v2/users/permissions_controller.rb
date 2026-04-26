# frozen_string_literal: true

module Api
  module V2
    module Users
      class PermissionsController < Api::V2::BaseController
        def show
          render_success(data: ::Users::PermissionMapService.new(current_user).call)
        end
      end
    end
  end
end
