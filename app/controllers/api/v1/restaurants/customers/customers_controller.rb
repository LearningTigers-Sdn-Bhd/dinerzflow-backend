# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Customers
        class CustomersController < BaseController
          before_action :set_restaurant
          before_action :set_customer, only: [ :show, :update, :destroy, :restore, :force_delete, :assign_label, :remove_label ]
          before_action :set_customers_by_ids, only: [ :bulk_archive, :bulk_restore, :bulk_force_delete ]

          def index
            authorize Customer, policy_class: ::Restaurants::CustomerPolicy

            scope = policy_scope(@restaurant.customers, policy_scope_class: ::Restaurants::CustomerPolicy::Scope)

            if form_only?
              scope = scope.kept

              if params[:q].present?
                scope = scope.where("name ILIKE :q OR email ILIKE :q OR phone ILIKE :q", q: "%#{params[:q]}%")
              end

              scope = scope.order(name: :asc)

              customers = scope.select(:public_id, :name, :phone, :email)

              render_success(data: customers.map { |c| customer_field_payload(c) })
              return
            end

            if params[:q].present?
              scope = scope.where("name ILIKE :q OR email ILIKE :q OR phone ILIKE :q", q: "%#{params[:q]}%")
            end

            if params[:status] == "archived"
              scope = scope.discarded
            elsif params[:status] == "all"
              # no filter — include both kept and discarded
            else
              scope = scope.kept
            end

            if params[:gender].present?
              scope = scope.where(gender: params[:gender])
            end

            if params[:age].present?
              case params[:age]
              when "below_18"
                scope = scope.where("age < ?", 18)
              when "20s"
                scope = scope.where(age: 20..29)
              when "30s"
                scope = scope.where(age: 30..39)
              when "40s"
                scope = scope.where(age: 40..49)
              when "above_50"
                scope = scope.where("age >= ?", 50)
              end
            end

            if params[:birth_month].present?
              scope = scope.where("EXTRACT(MONTH FROM birth_date) = ?", params[:birth_month])
            end

            # Handle dynamic sorting for custom labels
            if params[:sort_by] == "loyalty_points"
              direction = %w[asc desc].include?(params[:sort_order]&.downcase) ? params[:sort_order].downcase : "desc"
              scope = scope.left_joins(:customer_loyalty_point)
              scope = scope.order(Arel.sql("customer_loyalty_points.current_points #{direction} NULLS LAST, customers.created_at DESC"))
            elsif params[:sort_by]&.start_with?("custom_label_")
              payload = params[:sort_by].delete_prefix("custom_label_")
              custom_label = @restaurant.custom_labels.find_by(payload: payload)

              if custom_label
                direction = %w[asc desc].include?(params[:sort_order]&.downcase) ? params[:sort_order].downcase : "desc"

                # Join customer_labels for this specific custom_label
                # We use a LEFT OUTER JOIN to include customers who don't have this label yet
                # They will be sorted as NULL
                scope = scope.joins("LEFT OUTER JOIN customer_labels ON customer_labels.customer_id = customers.id AND customer_labels.custom_label_id = #{custom_label.id}")
                scope = scope.order(Arel.sql("customer_labels.value #{direction} NULLS LAST"))
              else
                scope = apply_sort(scope, permitted: %w[created_at updated_at name email phone age gender birth_date loyalty_points])
              end
            else
              scope = apply_sort(scope, permitted: %w[created_at updated_at name email phone age gender birth_date loyalty_points])
            end

            # Eager-load associations to avoid N+1 in customer_payload
            scope = scope.includes(:customer_loyalty_point, :customer_review, customer_labels: :custom_label)

            @pagy, @customers = pagy(scope, page: pagination_params[:page], limit: pagination_params[:per_page] || 10)

            render_success(
              data: @customers.map { |c| customer_payload(c) },
              meta: pagy_metadata(@pagy)
            )
          end

          def show
            authorize @customer, policy_class: ::Restaurants::CustomerPolicy
            render_success(data: customer_payload(@customer))
          end

          def create
            @customer = @restaurant.customers.new(customer_params)
            authorize @customer, policy_class: ::Restaurants::CustomerPolicy

            if @customer.save
              render_success(data: customer_payload(@customer), status: :created)
            else
              render_error(errors: @customer.errors.full_messages)
            end
          end

          def update
            authorize @customer, policy_class: ::Restaurants::CustomerPolicy

            if @customer.update(customer_params)
              render_success(data: customer_payload(@customer))
            else
              render_error(errors: @customer.errors.full_messages)
            end
          end

          def destroy
            authorize @customer, policy_class: ::Restaurants::CustomerPolicy

            if @customer.discard
              render_success(message: "Customer archived successfully")
            else
              render_error(errors: @customer.errors.full_messages)
            end
          end

          def restore
            authorize @customer, :restore?, policy_class: ::Restaurants::CustomerPolicy

            if @customer.undiscard
              render_success(message: "Customer restored successfully", data: customer_payload(@customer))
            else
              render_error(errors: @customer.errors.full_messages)
            end
          end

          def force_delete
            authorize @customer, :force_delete?, policy_class: ::Restaurants::CustomerPolicy
            @customer.destroy!
            render_success(message: "Customer permanently deleted")
          end

          def bulk_archive
            @customers.each { |c| authorize c, policy_class: ::Restaurants::CustomerPolicy }
            Customer.transaction do
              @customers.each(&:discard!)
            end
            render_success(message: "#{@customers.size} customer(s) archived successfully")
          rescue ActiveRecord::RecordInvalid => e
            render_error(errors: [ e.message ])
          end

          def bulk_restore
            @customers.each { |c| authorize c, :restore?, policy_class: ::Restaurants::CustomerPolicy }
            Customer.transaction do
              @customers.each(&:undiscard!)
            end
            render_success(message: "#{@customers.size} customer(s) restored successfully")
          rescue ActiveRecord::RecordInvalid => e
            render_error(errors: [ e.message ])
          end

          def bulk_force_delete
            @customers.each { |c| authorize c, :force_delete?, policy_class: ::Restaurants::CustomerPolicy }
            Customer.transaction do
              @customers.each(&:destroy!)
            end
            render_success(message: "#{@customers.size} customer(s) permanently deleted")
          end

          def assign_label
            authorize @customer, :assign_label?, policy_class: ::Restaurants::CustomerPolicy

            custom_label = @restaurant.custom_labels.find_by(id: params[:custom_label_id])
            return render_error(message: "Custom label not found", status: :not_found) unless custom_label

            customer_label = @customer.customer_labels.find_or_initialize_by(custom_label: custom_label)
            customer_label.value = params[:value]

            if customer_label.save
              render_success(data: customer_label_payload(customer_label))
            else
              render_error(errors: customer_label.errors.full_messages)
            end
          end

          def remove_label
            authorize @customer, :remove_label?, policy_class: ::Restaurants::CustomerPolicy

            custom_label = @restaurant.custom_labels.find_by(id: params[:custom_label_id])
            return render_error(message: "Custom label not found", status: :not_found) unless custom_label

            customer_label = @customer.customer_labels.find_by(custom_label: custom_label)
            return render_error(message: "Label assignment not found", status: :not_found) unless customer_label

            customer_label.destroy!
            render_success(message: "Label removed from customer successfully")
          end

          private

          def set_customer
            @customer = @restaurant.customers.find_by(public_id: params[:id]) ||
                        @restaurant.customers.find_by(id: params[:id])

            render_error(message: "Customer not found", status: :not_found) unless @customer
          end

          def set_customers_by_ids
            ids = Array(params[:ids])
            if ids.blank?
              render_error(message: "ids param is required", status: :unprocessable_content)
              return
            end
            @customers = @restaurant.customers.where(public_id: ids)
            missing = ids - @customers.map(&:public_id)
            if missing.any?
              render_error(message: "Customers not found: #{missing.join(', ')}", status: :not_found) and return
            end
          end

          def customer_params
            params.require(:customer).permit(
              :name, :email, :phone, :gender, :age, :birth_date,
              customer_labels_attributes: [ :id, :custom_label_id, :value, :_destroy ]
            )
          end

          def customer_payload(customer)
            {
              id: customer.id,
              public_id: customer.public_id,
              name: customer.name,
              email: customer.email,
              phone: customer.phone,
              gender: customer.gender,
              age: customer.age,
              birth_date: customer.birth_date,
              current_loyalty_points: customer.customer_loyalty_point&.current_points || 0,
              is_completed_review: customer.customer_review.present?,
              customer_review: customer_review_payload(customer.customer_review),
              deleted_at: customer.deleted_at,
              created_at: customer.created_at,
              updated_at: customer.updated_at,
              labels: customer.customer_labels.map { |cl| customer_label_payload(cl) }
            }
          end

          def customer_review_payload(customer_review)
            return nil unless customer_review

            {
              message: customer_review.message,
              proof_img_url: customer_review.proof_img_url,
              completed_at: customer_review.completed_at,
              star: customer_review.star
            }
          end

          def customer_field_payload(customer)
            {
              public_id: customer.public_id,
              name: customer.name,
              phone: customer.phone,
              email: customer.email
            }
          end

          def customer_label_payload(customer_label)
            {
              id: customer_label.id,
              custom_label_id: customer_label.custom_label_id,
              label: customer_label.custom_label.label,
              payload: customer_label.custom_label.payload,
              value: customer_label.value
            }
          end

          def form_only?
            ActiveModel::Type::Boolean.new.cast(params[:formOnly])
          end
        end
      end
    end
  end
end
