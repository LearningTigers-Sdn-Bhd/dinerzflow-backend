# frozen_string_literal: true

module Api
  module V1
    module Webhooks
      class VouchersController < Api::V1::BaseController
        skip_before_action :authenticate_user!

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
          result = service.get_customer_distributed_vouchers(
            phone: params[:phone],
            id: params[:id],
            public_id: params[:public_id]
          )

          render json: result, status: :ok
        end
      end
    end
  end
end
