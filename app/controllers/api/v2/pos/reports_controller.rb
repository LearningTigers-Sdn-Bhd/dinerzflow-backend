# frozen_string_literal: true

module Api
  module V2
    module Pos
      class ReportsController < BaseController
        before_action :authorize_manager!

        # from and to are dates in the restaurant's time zone.
        def sales
          from = params[:from].present? ? Date.iso8601(params[:from]) : Time.zone.today
          to = params[:to].present? ? Date.iso8601(params[:to]) : from
          return render_error(message: "to must not be before from") if to < from

          range = from.in_time_zone.beginning_of_day..to.in_time_zone.end_of_day
          render_success(data: ::Pos::SalesReportService.new(restaurant: @restaurant, range: range).call)
        rescue Date::Error
          render_error(message: "Invalid date format. Use YYYY-MM-DD")
        end
      end
    end
  end
end
