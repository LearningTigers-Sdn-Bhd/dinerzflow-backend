# frozen_string_literal: true

module Api
  module V2
    module Vouchers
      class BatchesController < BaseController
        before_action :set_batch, only: [ :show, :resend ]

        def index
          scope = authorized_batches_scope.includes(:restaurant, :vouchers, :customers)
          scope = filter_batches_by_restaurant(scope)
          return if performed?

          scope = scope.where("voucher_batches.event_message ILIKE :q OR voucher_batches.public_id ILIKE :q", q: "%#{params[:q]}%") if params[:q].present?
          scope = apply_sort(scope, permitted: %w[created_at updated_at event_message public_id])

          @pagy, batches = pagy(scope, page: pagination_params[:page], limit: pagination_params[:per_page] || 15)
          render_success(data: serialize_batches(batches), meta: pagy_metadata(@pagy))
        end

        def show
          authorize @batch, policy_class: ::Restaurants::VoucherBatchPolicy
          render_success(data: serialize_batch(@batch, include_details: true))
        end

        def resend
          authorize @batch, :resend?, policy_class: ::Restaurants::VoucherBatchPolicy

          result = ::Vouchers::DistributionService.new(restaurant_id: @batch.restaurant.public_id).resend_batch(batch_public_id: @batch.public_id)
          if result[:success]
            render_success(data: { id: @batch.public_id, resent: true })
          else
            render_error(message: result[:message], status: :unprocessable_content)
          end
        end

        def bulk_resend
          batch_ids = Array(params[:ids]).compact_blank
          return render_error(message: "ids param is required", status: :unprocessable_content) if batch_ids.blank?

          batches = authorized_batches_scope.where(public_id: batch_ids)
          missing_ids = batch_ids - batches.map(&:public_id)
          return render_error(message: "Voucher batches not found: #{missing_ids.join(', ')}", status: :not_found) if missing_ids.any?

          batches.each { |batch| authorize batch, :bulk_resend?, policy_class: ::Restaurants::VoucherBatchPolicy }
          batches.group_by(&:restaurant).each_value do |restaurant_batches|
            ::Vouchers::DistributionService.new(restaurant_id: restaurant_batches.first.restaurant.public_id).bulk_resend_batches(batch_public_ids: restaurant_batches.map(&:public_id))
          end

          render_success(data: batch_ids.map { |id| { id: id, resent: true } })
        end

        private

        def set_batch
          @batch = authorized_batches_scope.includes(:restaurant, :vouchers, customers: { customer_labels: :custom_label }).find_by!(public_id: params[:id])
        end

        def filter_batches_by_restaurant(scope)
          return scope unless params[:restaurant_id].present?

          require_restaurant!
          return scope if performed?

          scope.where(restaurant_id: @restaurant.id)
        end

        def serialize_batches(batches)
          Api::V2::Vouchers::VoucherBatchSerializer.new(batches).serializable_hash
        end

        def serialize_batch(batch, include_details: false)
          Api::V2::Vouchers::VoucherBatchSerializer.new(batch, params: { include_details: include_details }).serializable_hash
        end
      end
    end
  end
end
