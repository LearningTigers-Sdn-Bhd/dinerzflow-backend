# frozen_string_literal: true

module Api
  module V2
    module Webhooks
      class VouchersController < BaseController
        skip_before_action :authorize_restaurant_access, only: [ :batch_claim ]

        def distribute
          phone = params[:phone].to_s.strip
          return render_error(message: "phone is required", status: :bad_request) if phone.blank?
          return render_error(message: "name and email are not accepted on this endpoint", status: :unprocessable_content) if params[:name].present? || params[:email].present?

          voucher_ids = Array(params[:voucher_ids]).compact_blank
          voucher_codes = Array(params[:voucher_codes]).compact_blank.map(&:upcase)
          return render_error(message: "voucher_ids or voucher_codes is required", status: :bad_request) if voucher_ids.blank? && voucher_codes.blank?

          customer = @restaurant.customers.find_by(phone: phone)
          return render_error(message: "Customer not found.", status: :not_found) unless customer

          vouchers = @restaurant.vouchers.active.where(public_id: voucher_ids)
          vouchers_by_code = @restaurant.vouchers.active.where(code: voucher_codes)
          target_vouchers = (vouchers.to_a + vouchers_by_code.to_a).uniq
          return render_error(message: "No valid active vouchers found for distribution.", status: :unprocessable_content) if target_vouchers.empty?

          result = ::Vouchers::DistributionService.new(restaurant_id: @restaurant.public_id).distribute_to_selected_customers(
            voucher_public_ids: target_vouchers.map(&:public_id),
            customer_public_ids: [ customer.public_id ]
          )

          customer_vouchers = CustomerVoucher.where(customer: customer, voucher: target_vouchers)
                                            .select(:public_id, :code)
                                            .map { |cv| { public_id: cv.public_id, code: cv.code } }

          render_success(data: {
            customer_vouchers: customer_vouchers,
            distributed_count: result[:distributed_count],
            skipped_count: result[:skipped_count],
            skipped_customers: result[:skipped_customers]
          })
        end

        def customer_vouchers
          customer = resolve_customer_lookup
          return if performed?

          result = ::Vouchers::DistributionService.new(restaurant_id: @restaurant.public_id).get_customer_vouchers(
            phone: params[:phone],
            public_id: params[:customer_public_id],
            full_details: false
          )

          if result[:success]
            render_success(data: result.except(:success, :message).merge(customer: result[:customer]))
          else
            render_error(message: result[:message], status: :unprocessable_content)
          end
        end

        def batch_claim
          batch_id = params[:batch_id].to_s.strip
          phone = params[:phone].to_s.strip
          return render_error(message: "batch_id is required", status: :bad_request) if batch_id.blank?
          return render_error(message: "phone is required", status: :bad_request) if phone.blank?

          batch = VoucherBatch.find_by!(public_id: batch_id)
          authorize_restaurant_record!(batch.restaurant)
          return if performed?

          customer = @restaurant.customers.find_by!(phone: phone)
          is_authorized = batch.scope == "all" || batch.voucher_batch_customers.exists?(customer_id: customer.id)
          return render_error(message: "You are not authorized to claim this voucher batch.", status: :forbidden) unless is_authorized

          voucher_ids = batch.voucher_batch_vouchers.pluck(:voucher_id)
          customer_vouchers = CustomerVoucher.where(customer: customer, voucher_id: voucher_ids)
                                            .select(:public_id, :code)
                                            .map { |cv| { public_id: cv.public_id, code: cv.code } }

          render_success(data: {
            phone: customer.phone,
            customer_vouchers: customer_vouchers,
            event_message: batch.event_message
          })
        rescue ActiveRecord::RecordNotFound
          render_error(message: "Invalid batch ID or phone number.", status: :not_found)
        end

        private

        def resolve_customer_lookup
          phone = params[:phone].to_s.strip
          public_id = params[:customer_public_id].to_s.strip
          return @restaurant.customers.find_by(phone: phone) if phone.present?
          return @restaurant.customers.find_by(public_id: public_id) if public_id.present?

          render_error(message: "phone or customer_public_id is required", status: :bad_request)
        end
      end
    end
  end
end
