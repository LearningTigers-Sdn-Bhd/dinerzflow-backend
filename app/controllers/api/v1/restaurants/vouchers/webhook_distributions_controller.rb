# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Vouchers
        class WebhookDistributionsController < Api::V1::BaseController
          skip_before_action :authenticate_user! # Webhooks from n8n use other auth or are handled by restaurant context

          def auto_distribute
            service = ::Vouchers::DistributionService.new(restaurant_id: params[:restaurant_id])
            result = service.distribute_to_customer(
              phone: params[:phone],
              name: params[:name],
              email: params[:email],
              voucher_code: params[:voucher_code],
              voucher_id: params[:voucher_id]
            )

            if result[:success]
              render json: result, status: :ok
            else
              render json: result, status: :unprocessable_content
            end
          end

          def auto_distribute_all
            service = ::Vouchers::DistributionService.new(restaurant_id: params[:restaurant_id])
            result = service.distribute_all_to_customer(
              phone: params[:phone],
              name: params[:name],
              email: params[:email]
            )

            if result[:success]
              render json: result, status: :ok
            else
              render json: result, status: :unprocessable_content
            end
          end

          def fetch_customer_vouchers
            service = ::Vouchers::DistributionService.new(restaurant_id: params[:restaurant_id])
            result = service.get_customer_distributed_vouchers(
              phone: params[:phone],
              id: params[:id],
              public_id: params[:public_id]
            )

            if result[:success]
              render json: result, status: :ok
            else
              render json: result, status: :unprocessable_content
            end
          end
        end
      end
    end
  end
end
