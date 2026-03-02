# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Customers
        class CustomerLogsController < BaseController
          before_action :set_restaurant
          before_action :set_customer

          def index
            authorize CustomerLog, policy_class: ::Restaurants::CustomerLogPolicy

            scope = @customer.customer_logs.order(created_at: :desc)

            @pagy, @logs = pagy(scope, limit: params[:per_page] || 10)

            render_success(
              data: @logs.map { |log| customer_log_payload(log) },
              meta: pagy_metadata(@pagy)
            )
          end

          def create
            authorize CustomerLog, policy_class: ::Restaurants::CustomerLogPolicy

            @log = @customer.customer_logs.new(customer_log_params)

            if @log.save
              render_success(data: customer_log_payload(@log), status: :created)
            else
              render_error(errors: @log.errors.full_messages)
            end
          end

          private

          def set_restaurant
            @restaurant = Restaurant.find_by(public_id: params[:restaurant_id]) ||
                          Restaurant.find_by(id: params[:restaurant_id])

            render_error(message: "Restaurant not found", status: :not_found) unless @restaurant
          end

          def set_customer
            @customer = @restaurant.customers.find_by(public_id: params[:customer_id]) ||
                        @restaurant.customers.find_by(id: params[:customer_id])

            render_error(message: "Customer not found", status: :not_found) unless @customer
          end

          def customer_log_params
            params.require(:customer_log).permit(:action_name, :action_description)
          end

          def customer_log_payload(log)
            {
              id: log.id,
              customer_id: log.customer_id,
              action_name: log.action_name,
              action_description: log.action_description,
              created_at: log.created_at
            }
          end
        end
      end
    end
  end
end
