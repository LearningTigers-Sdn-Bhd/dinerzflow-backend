# frozen_string_literal: true

module Api
  module V2
    module Pos
      class MenuImportsController < BaseController
        before_action :authorize_manager!

        def create
          render_success(data: ::Pos::MenuImportService.new(@restaurant).call(params[:csv]), status: :created)
        end
      end
    end
  end
end
