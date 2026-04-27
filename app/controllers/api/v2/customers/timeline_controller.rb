# frozen_string_literal: true

module Api
  module V2
    module Customers
      class TimelineController < BaseController
        before_action :set_customer

        def index
          authorize CustomerLog, policy_class: ::Restaurants::CustomerLogPolicy

          scope = @customer.customer_logs.order(created_at: :desc)
          @pagy, logs = pagy(scope, page: pagination_params[:page], limit: pagination_params[:per_page] || 10)

          render_success(
            data: Api::V2::Customers::CustomerTimelineEntrySerializer.new(logs).serializable_hash,
            meta: pagy_metadata(@pagy)
          )
        end

        def create
          authorize CustomerLog, policy_class: ::Restaurants::CustomerLogPolicy

          log = @customer.customer_logs.new(customer_log_params)
          if log.save
            render_success(data: Api::V2::Customers::CustomerTimelineEntrySerializer.new(log).serializable_hash, status: :created)
          else
            render_error(errors: log.errors)
          end
        end

        private

        def customer_log_params
          p = params.key?(:timeline) ? params.require(:timeline) : params
          p.permit(:action_name, :action_description)
        end
      end
    end
  end
end
