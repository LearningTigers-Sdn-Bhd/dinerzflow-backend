# frozen_string_literal: true

module Api
  module V2
    module Dashboard
      class OverviewsController < Api::V2::BaseController
        def index
          authorize :dashboard_overview, :index?, policy_class: ::Dashboard::OverviewPolicy

          data = ::Dashboard::UserOverviewService.new(current_user).call
          # Dashboard overview is often a complex hash, so we can wrap it or serialize it.
          # If it's a non-reusable operational payload, we can use a lightweight serializer.
          render_success(data: Api::V2::Dashboard::OverviewSerializer.new(data).serializable_hash)
        end
      end
    end
  end
end
