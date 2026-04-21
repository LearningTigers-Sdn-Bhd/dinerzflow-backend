# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Vouchers
        class VoucherBatchesController < BaseController
          auth_mode :jwt_or_api_key
          before_action :set_restaurant
          before_action :set_voucher_batch, only: [ :show, :resend ]

          def index
            authorize VoucherBatch, policy_class: ::Restaurants::VoucherBatchPolicy

            scope = policy_scope(@restaurant.voucher_batches, policy_scope_class: ::Restaurants::VoucherBatchPolicy::Scope)

            # Filtering
            if params[:q].present?
              scope = scope.where("event_message ILIKE :q OR public_id ILIKE :q", q: "%#{params[:q]}%")
            end

            # Sorting
            scope = apply_sort(scope, permitted: %w[created_at updated_at event_message public_id])

            # Pagination
            @pagy, @voucher_batches = pagy(scope, page: pagination_params[:page], limit: pagination_params[:per_page] || 15)

            render_success(
              data: @voucher_batches.map { |vb| voucher_batch_payload(vb) },
              meta: pagy_metadata(@pagy)
            )
          end

          def show
            authorize @voucher_batch, policy_class: ::Restaurants::VoucherBatchPolicy
            render_success(data: voucher_batch_payload(@voucher_batch, include_associations: true))
          end

          def resend
            authorize @voucher_batch, policy_class: ::Restaurants::VoucherBatchPolicy

            service = ::Vouchers::DistributionService.new(restaurant_id: @restaurant.id)
            result = service.resend_batch(batch_public_id: @voucher_batch.public_id)

            if result[:success]
              render_success(message: result[:message])
            else
              render_error(message: result[:message])
            end
          end

          def bulk_resend
            authorize VoucherBatch, policy_class: ::Restaurants::VoucherBatchPolicy

            batch_ids = Array(params[:ids])
            if batch_ids.blank?
              return render_error(message: "Batch IDs are required")
            end

            service = ::Vouchers::DistributionService.new(restaurant_id: @restaurant.id)
            result = service.bulk_resend_batches(batch_public_ids: batch_ids)

            render_success(message: result[:message])
          end

          private

          def set_voucher_batch
            @voucher_batch = @restaurant.voucher_batches.find_by!(public_id: params[:id])
          end

          def voucher_batch_payload(batch, include_associations: false)
            payload = {
              public_id: batch.public_id,
              event_message: batch.event_message,
              scope: batch.scope,
              created_at: batch.created_at&.utc&.iso8601,
              updated_at: batch.updated_at&.utc&.iso8601,
              voucher_codes: batch.vouchers.pluck(:code),
              customer_count: batch.customers.count
            }

            if include_associations
              payload[:customers] = batch.customers.includes(customer_labels: :custom_label).map do |customer|
                {
                  public_id: customer.public_id,
                  name: customer.name,
                  phone: customer.phone,
                  email: customer.email,
                  age: customer.age,
                  gender: customer.gender,
                  custom_labels: customer.customer_labels.map { |cl| { id: cl.custom_label_id, name: cl.custom_label.label, value: cl.value } }
                }
              end
              payload[:vouchers] = batch.vouchers.map do |voucher|
                {
                  public_id: voucher.public_id,
                  name: voucher.name,
                  code: voucher.code
                }
              end
            end

            payload
          end
        end
      end
    end
  end
end
