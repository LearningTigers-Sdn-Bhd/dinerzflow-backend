# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Vouchers
        class WebhookDistributionsController < Api::V1::BaseController
          skip_before_action :authenticate_user! # Webhooks from n8n use other auth or are handled by restaurant context

          def auto_distribute
            service = VoucherDistributionService.new(restaurant_id: params[:restaurant_id])
            result = service.distribute_one(phone: params[:phone], voucher_code: params[:voucher_code])

            if result[:success]
              render json: result, status: :ok
            else
              render json: result, status: :unprocessable_entity
            end
          end

          def auto_distribute_all
            service = VoucherDistributionService.new(restaurant_id: params[:restaurant_id])
            result = service.distribute_all(phone: params[:phone])

            if result[:success]
              render json: result, status: :ok
            else
              render json: result, status: :unprocessable_entity
            end
          end

          def redeem
            service = VoucherDistributionService.new(restaurant_id: params[:restaurant_id])
            result = service.redeem(public_id: params[:public_id])

            if result[:success]
              render json: result, status: :ok
            else
              render json: result, status: :unprocessable_entity
            end
          end
        end
      end
    end
  end
end
