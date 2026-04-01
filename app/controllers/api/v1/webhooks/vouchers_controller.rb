# frozen_string_literal: true

module Api
  module V1
    module Webhooks
      class VouchersController < Api::V1::Webhooks::BaseController
        def auto_distribute
          service = ::Vouchers::DistributionService.new(restaurant_id: params[:restaurant_public_id])
          result = service.distribute_to_customer(
            phone: params[:phone],
            name: params[:name],
            email: params[:email],
            voucher_code: params[:voucher_code],
            voucher_id: params[:voucher_id]
          )

          render json: result, status: :ok
        end

        def auto_distribute_all
          service = ::Vouchers::DistributionService.new(restaurant_id: params[:restaurant_public_id])
          result = service.distribute_all_to_customer(
            phone: params[:phone],
            name: params[:name],
            email: params[:email]
          )

          render json: result, status: :ok
        end

        def bulk_distribute
          service = ::Vouchers::DistributionService.new(restaurant_id: params[:restaurant_public_id])
          result = service.bulk_distribute_to_customer(
            phone: params[:phone],
            name: params[:name],
            email: params[:email],
            voucher_codes: params[:voucher_codes],
            voucher_ids: params[:voucher_ids]
          )

          render json: result, status: :ok
        end

        def fetch_customer_vouchers
          service = ::Vouchers::DistributionService.new(restaurant_id: params[:restaurant_public_id])
          result = service.get_customer_vouchers(
            phone: params[:phone],
            id: params[:id],
            public_id: params[:public_id],
            full_details: false
          )

          render json: result, status: :ok
        end

        def claim_batch
          batch = VoucherBatch.find_by!(public_id: params[:batch_id])
          restaurant = batch.restaurant
          customer = restaurant.customers.find_by!(phone: params[:phone])

          # Optimized Authorization check
          is_authorized = if batch.scope == "all"
                            true
                          else
                            batch.voucher_batch_customers.exists?(customer_id: customer.id)
                          end

          if is_authorized
            # Fast relational lookup
            voucher_ids = batch.voucher_batch_vouchers.pluck(:voucher_id)
            customer_voucher_ids = CustomerVoucher.where(customer: customer, voucher_id: voucher_ids).pluck(:public_id)

            render json: {
              success: true,
              phone: customer.phone,
              voucher_public_ids: customer_voucher_ids,
              event_message: batch.event_message
            }, status: :ok
          else
            render json: { success: false, message: "You are not authorized to claim this voucher batch." }, status: :forbidden
          end
        rescue ActiveRecord::RecordNotFound => e
          render json: { success: false, message: "Invalid batch ID or phone number." }, status: :not_found
        end
      end
    end
  end
end
