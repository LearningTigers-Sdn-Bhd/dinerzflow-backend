# frozen_string_literal: true

module Api
  module V2
    module Customers
      class BaseController < Api::V2::BaseController
        around_action :with_restaurant_time_zone

        private

        def authorized_customers_scope
          policy_scope(Customer, policy_scope_class: ::Restaurants::CustomerPolicy::Scope)
        end

        def current_restaurant
          return @current_restaurant if defined?(@current_restaurant)

          identifier = params[:restaurant_id] || params.dig(:customer, :restaurant_id)
          @current_restaurant = identifier.present? ? Restaurant.find_by(public_id: identifier) : nil
        end

        def require_restaurant!
          @restaurant = current_restaurant
          return if @restaurant.present?

          render_error(message: "Restaurant not found", status: :not_found)
        end

        def set_customer
          @customer = authorized_customers_scope
                        .includes(:customer_loyalty_point, :customer_review, customer_labels: :custom_label)
                        .find_by!(public_id: params[:id])
        end

        def with_restaurant_time_zone
          restaurant = current_restaurant || @customer&.restaurant
          return yield unless restaurant&.timezone.present?

          Time.use_zone(restaurant.timezone) { yield }
        end

        def archive_customer!(customer)
          customer.archive!
          customer.discard! unless customer.discarded?
        end

        def restore_customer!(customer)
          customer.restore!
          customer.undiscard! if customer.discarded?
        end
      end
    end
  end
end
