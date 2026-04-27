# frozen_string_literal: true

module Api
  module V2
    module Customers
      class LabelsController < BaseController
        before_action :set_customer

        def update
          authorize @customer, :assign_label?, policy_class: ::Restaurants::CustomerPolicy

          custom_label = @customer.restaurant.custom_labels.find_by(id: params[:custom_label_id])
          return render_error(message: "Custom label not found", status: :not_found) unless custom_label

          customer_label = @customer.customer_labels.find_or_initialize_by(custom_label: custom_label)
          customer_label.value = params[:value]

          if customer_label.save
            render_success(data: serialize_customer_label(customer_label))
          else
            render_error(errors: customer_label.errors)
          end
        end

        def destroy
          authorize @customer, :remove_label?, policy_class: ::Restaurants::CustomerPolicy

          custom_label = @customer.restaurant.custom_labels.find_by(id: params[:custom_label_id])
          return render_error(message: "Custom label not found", status: :not_found) unless custom_label

          customer_label = @customer.customer_labels.find_by(custom_label: custom_label)
          return render_error(message: "Label assignment not found", status: :not_found) unless customer_label

          customer_label.destroy!
          render_success(data: { custom_label_id: custom_label.id, removed: true })
        end

        private

        def serialize_customer_label(customer_label)
          {
            id: customer_label.id,
            custom_label_id: customer_label.custom_label_id,
            label: customer_label.custom_label.label,
            payload: customer_label.custom_label.payload,
            value: customer_label.value
          }
        end
      end
    end
  end
end
