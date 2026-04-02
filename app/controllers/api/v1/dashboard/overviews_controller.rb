# frozen_string_literal: true

module Api
  module V1
    module Dashboard
      class OverviewsController < Api::V1::BaseController
        def index
          authorize :dashboard_overview, :index?, policy_class: ::Dashboard::OverviewPolicy

          render_success(data: ::Dashboard::UserOverviewService.new(current_user).call)
        end
      end
    end
  end
end
