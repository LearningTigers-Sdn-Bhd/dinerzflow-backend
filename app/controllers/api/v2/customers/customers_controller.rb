# frozen_string_literal: true

module Api
  module V2
    module Customers
      class CustomersController < BaseController
        before_action :set_customer, only: [ :show, :update, :destroy, :purge ]
        before_action :set_customers_by_ids, only: [ :bulk_lifecycle, :bulk_purge ]

        def index
          authorize Customer, policy_class: ::Restaurants::CustomerPolicy

          scope = authorized_customers_scope
                    .includes(:customer_loyalty_point, :customer_review, customer_labels: :custom_label)

          scope = filter_by_restaurant(scope)
          return if performed?

          if @restaurant&.restaurant_features&.enabled&.exists?(feature: :pos_system_integration)
            scope = scope.includes(:customer_synced_ids)
          end

          scope = scope.where("customers.name ILIKE :q OR customers.email ILIKE :q OR customers.phone ILIKE :q", q: "%#{params[:q]}%") if params[:q].present?
          scope = apply_lifecycle_filter(scope)
          scope = scope.where(gender: params[:gender]) if params[:gender].present?
          scope = apply_age_filter(scope)
          scope = scope.where("EXTRACT(MONTH FROM birth_date) = ?", params[:birth_month]) if params[:birth_month].present?
          scope = scope.kept if form_only?
          scope = apply_customer_sort(scope)

          @pagy, customers = pagy(scope, page: pagination_params[:page], limit: pagination_params[:per_page] || 10)
          render_success(data: serialize_customers(customers), meta: pagy_metadata(@pagy))
        end

        def show
          authorize @customer, policy_class: ::Restaurants::CustomerPolicy
          render_success(data: serialize_customer(@customer))
        end

        def create
          require_restaurant!
          return if performed?

          customer = @restaurant.customers.new(customer_params)
          authorize customer, policy_class: ::Restaurants::CustomerPolicy

          if customer.save
            ::PosIntegrations::PushCustomerJob.perform_later(customer.id)
            render_success(data: serialize_customer(reload_customer(customer)), status: :created)
          else
            render_error(errors: customer.errors)
          end
        end

        def update
          authorize @customer, policy_class: ::Restaurants::CustomerPolicy

          if @customer.update(customer_params)
            render_success(data: serialize_customer(reload_customer(@customer)))
          else
            render_error(errors: @customer.errors)
          end
        end

        def destroy
          authorize @customer, policy_class: ::Restaurants::CustomerPolicy
          archive_customer!(@customer)
          render_success(data: serialize_customer(reload_customer(@customer)))
        end

        def bulk_lifecycle
          lifecycle_state = params[:lifecycle_state].to_s
          return render_invalid_lifecycle_state if lifecycle_state.blank? || !%w[active archived].include?(lifecycle_state)

          Customer.transaction do
            @customers.each do |customer|
              authorize customer, lifecycle_state == "active" ? :restore? : :destroy?, policy_class: ::Restaurants::CustomerPolicy
              lifecycle_state == "active" ? restore_customer!(customer) : archive_customer!(customer)
            end
          end

          render_success(data: serialize_customers(reload_customers(@customers)))
        end

        def purge
          authorize @customer, :force_delete?, policy_class: ::Restaurants::CustomerPolicy
          @customer.destroy!
          render_success(data: { id: params[:id], purged: true })
        end

        def bulk_purge
          @customers.each { |customer| authorize customer, :force_delete?, policy_class: ::Restaurants::CustomerPolicy }
          ids = @customers.map(&:public_id)

          Customer.transaction do
            @customers.each(&:destroy!)
          end

          render_success(data: ids.map { |id| { id: id, purged: true } })
        end

        private

        def set_customers_by_ids
          ids = Array(params[:ids]).compact_blank
          return render_error(message: "ids param is required", status: :unprocessable_content) if ids.blank?

          @customers = authorized_customers_scope.where(public_id: ids)
          missing_ids = ids - @customers.map(&:public_id)
          return if missing_ids.empty?

          render_error(errors: missing_ids.map { |id| { code: "not_found", field: "ids", message: "Customer not found: #{id}" } }, status: :not_found)
        end

        def customer_params
          # Support both flattened and nested parameters for backward compatibility
          p = params.key?(:customer) ? params.require(:customer) : params
          p.permit(
            :restaurant_id, :name, :email, :phone, :gender, :age, :birth_date, :lifecycle_state,
            customer_labels_attributes: [ :id, :custom_label_id, :value, :_destroy ]
          ).except(:restaurant_id)
        end

        def filter_by_restaurant(scope)
          return scope unless params[:restaurant_id].present?

          require_restaurant!
          return scope if performed?

          scope.where(restaurant_id: @restaurant.id)
        end

        def apply_lifecycle_filter(scope)
          case params[:lifecycle_state]
          when "archived"
            scope.where(lifecycle_state: :archived)
          when "all"
            scope
          else
            scope.where(lifecycle_state: :active)
          end
        end

        def apply_age_filter(scope)
          case params[:age]
          when "below_18" then scope.where("age < ?", 18)
          when "20s" then scope.where(age: 20..29)
          when "30s" then scope.where(age: 30..39)
          when "40s" then scope.where(age: 40..49)
          when "above_50" then scope.where("age >= ?", 50)
          else scope
          end
        end

        def apply_customer_sort(scope)
          if params[:sort_by] == "loyalty_points"
            direction = %w[asc desc].include?(params[:sort_order]&.downcase) ? params[:sort_order].downcase : "desc"
            scope.left_joins(:customer_loyalty_point)
                 .order(Arel.sql("customer_loyalty_points.current_points #{direction} NULLS LAST, customers.created_at DESC"))
          elsif params[:sort_by]&.start_with?("custom_label_")
            payload = params[:sort_by].delete_prefix("custom_label_")
            custom_label = current_restaurant&.custom_labels&.find_by(payload: payload)

            if custom_label
              direction = %w[asc desc].include?(params[:sort_order]&.downcase) ? params[:sort_order].downcase : "desc"
              scope.joins("LEFT OUTER JOIN customer_labels ON customer_labels.customer_id = customers.id AND customer_labels.custom_label_id = #{custom_label.id}")
                   .order(Arel.sql("customer_labels.value #{direction} NULLS LAST"))
            else
              apply_sort(scope, permitted: %w[created_at updated_at name email phone age gender birth_date loyalty_points])
            end
          else
            apply_sort(scope, permitted: %w[created_at updated_at name email phone age gender birth_date loyalty_points])
          end
        end

        def form_only?
          ActiveModel::Type::Boolean.new.cast(params[:form_only]) || ActiveModel::Type::Boolean.new.cast(params[:formOnly])
        end

        def render_invalid_lifecycle_state
          render_error(errors: [ { code: "invalid", field: "lifecycle_state", message: "lifecycle_state must be active or archived" } ], status: :unprocessable_content)
        end

        def serialize_customer(customer)
          Api::V2::Customers::CustomerSerializer.new(customer).serializable_hash
        end

        def serialize_customers(customers)
          Api::V2::Customers::CustomerSerializer.new(customers).serializable_hash
        end

        def reload_customer(customer)
          scope = Customer.includes(:customer_loyalty_point, :customer_review, customer_labels: :custom_label)
          scope = scope.includes(:customer_synced_ids) if customer.restaurant.restaurant_features.enabled.exists?(feature: :pos_system_integration)
          scope.find(customer.id)
        end

        def reload_customers(customers)
          return [] if customers.empty?
          
          scope = Customer.where(id: customers.map(&:id)).includes(:customer_loyalty_point, :customer_review, customer_labels: :custom_label)
          scope = scope.includes(:customer_synced_ids) if customers.first.restaurant.restaurant_features.enabled.exists?(feature: :pos_system_integration)
          scope
        end
      end
    end
  end
end
