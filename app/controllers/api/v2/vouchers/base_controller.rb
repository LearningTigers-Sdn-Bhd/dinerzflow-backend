# frozen_string_literal: true

module Api
  module V2
    module Vouchers
      class BaseController < Api::V2::BaseController
        auth_mode :jwt_or_api_key

        around_action :with_restaurant_time_zone

        private

        def authorized_vouchers_scope
          policy_scope(Voucher, policy_scope_class: ::Restaurants::VoucherPolicy::Scope)
        end

        def authorized_batches_scope
          policy_scope(VoucherBatch, policy_scope_class: ::Restaurants::VoucherBatchPolicy::Scope)
        end

        def authorized_restaurant_ids
          authorized_vouchers_scope.select(:restaurant_id).distinct
        end

        def current_restaurant
          return @current_restaurant if defined?(@current_restaurant)

          identifier = restaurant_scope_identifier
          @current_restaurant = identifier.present? ? Restaurant.find_by(public_id: identifier) : nil
        end

        def require_restaurant!
          @restaurant = current_restaurant
          return if @restaurant.present?

          render_error(message: "Restaurant not found", status: :not_found)
        end

        def restaurant_scope_identifier
          params[:restaurant_id] ||
            params.dig(:voucher, :restaurant_id) ||
            params.dig(:distribution, :restaurant_id) ||
            params.dig(:batch, :restaurant_id)
        end

        def with_restaurant_time_zone
          restaurant = current_restaurant
          return yield unless restaurant&.timezone.present?

          Time.use_zone(restaurant.timezone) { yield }
        end

        def archive_voucher!(voucher)
          voucher.archive!
          voucher.discard! unless voucher.discarded?
        end

        def restore_voucher!(voucher)
          voucher.restore!
          voucher.undiscard! if voucher.discarded?
        end

        def serialize_voucher(voucher)
          Api::V2::Vouchers::VoucherSerializer.new(voucher, params: { base_url: request.base_url }).serializable_hash
        end

        def serialize_vouchers(vouchers)
          Api::V2::Vouchers::VoucherSerializer.new(vouchers, params: { base_url: request.base_url }).serializable_hash
        end
      end
    end
  end
end
