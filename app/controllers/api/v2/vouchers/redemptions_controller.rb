# frozen_string_literal: true

module Api
  module V2
    module Vouchers
      class RedemptionsController < BaseController
        def create
          customer_voucher = authorized_customer_vouchers_scope.includes(:voucher, :customer).find_by!(public_id: params[:id])
          authorize customer_voucher.voucher, :redeem?, policy_class: ::Restaurants::VoucherPolicy

          result = ::Vouchers::RedemptionService.new(authorized_restaurant_ids: [ customer_voucher.voucher.restaurant_id ]).redeem(
            identifier: customer_voucher.public_id,
            redeemer_id: current_user.id,
            original_amount: params[:original_amount],
            final_amount: params[:final_amount],
            discounted_amount: params[:discounted_amount]
          )

          if result[:success]
            redemption = customer_voucher.reload.redemptions.order(redeemed_at: :desc, created_at: :desc).first
            render_success(data: Api::V2::Vouchers::VoucherRedemptionSerializer.new(redemption).serializable_hash, status: :created)
          else
            render_error(message: result[:message], status: :unprocessable_content)
          end
        end

        def prepare
          customer_voucher = authorized_customer_vouchers_scope.includes(:voucher, :customer).find_by!(public_id: params[:id])
          authorize customer_voucher.voucher, :redeem?, policy_class: ::Restaurants::VoucherPolicy

          # Ensure POS integration is enabled for this restaurant
          restaurant = customer_voucher.voucher.restaurant

          unless ::PosIntegrations::FeatureGate.voucher_webhook_redemption_enabled?(restaurant)
            return render_error(message: "POS webhook redemption is not enabled for this restaurant", status: :forbidden)
          end

          result = ::Vouchers::RedemptionService.new(authorized_restaurant_ids: [ restaurant.id ]).redeem(
            identifier: customer_voucher.public_id,
            pos_sync: true
          )

          if result[:success]
            render_success(data: result[:data])
          else
            render_error(message: result[:message], status: :unprocessable_content)
          end
        end

        def cancel_prepare
          customer_voucher = authorized_customer_vouchers_scope.includes(:voucher).find_by!(public_id: params[:id])
          authorize customer_voucher.voucher, :redeem?, policy_class: ::Restaurants::VoucherPolicy

          result = ::Vouchers::RedemptionService.new(authorized_restaurant_ids: [ customer_voucher.voucher.restaurant_id ]).cancel_prepare_pos_redemption(
            identifier: customer_voucher.public_id
          )

          if result[:success]
            render_success(data: { message: result[:message] })
          else
            render_error(message: result[:message], status: :unprocessable_content)
          end
        end

        def status
          customer_voucher = authorized_customer_vouchers_scope.includes(:voucher).find_by!(public_id: params[:id])
          authorize customer_voucher.voucher, :redeem?, policy_class: ::Restaurants::VoucherPolicy

          result = ::Vouchers::RedemptionService.new(authorized_restaurant_ids: [ customer_voucher.voucher.restaurant_id ]).pos_redemption_status(
            identifier: customer_voucher.public_id
          )

          if result[:success]
            payload = result[:data].dup
            if payload[:redemption]
              payload[:redemption] = Api::V2::Vouchers::VoucherRedemptionSerializer.new(payload[:redemption]).serializable_hash
            end

            render_success(data: payload)
          else
            render_error(message: result[:message], status: :unprocessable_content)
          end
        end

        private

        def authorized_customer_vouchers_scope
          CustomerVoucher.joins(:voucher).where(vouchers: { restaurant_id: authorized_restaurant_ids })
        end
      end
    end
  end
end
