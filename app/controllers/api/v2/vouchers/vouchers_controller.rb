# frozen_string_literal: true

module Api
  module V2
    module Vouchers
      class VouchersController < BaseController
        before_action :set_voucher, only: [ :show, :update, :destroy, :purge ]
        before_action :set_vouchers_by_ids, only: [ :bulk_lifecycle, :bulk_visibility, :bulk_purge ]

        def index
          scope = authorized_vouchers_scope.includes(:restaurant)
          scope = filter_by_restaurant(scope)
          return if performed?

          scope = scope.where("vouchers.name ILIKE :q OR vouchers.code ILIKE :q", q: "%#{params[:q]}%") if params[:q].present?
          scope = apply_lifecycle_filter(scope)
          scope = apply_sort(scope, permitted: %w[created_at updated_at name code valid_from valid_until])

          @pagy, vouchers = pagy(scope, page: pagination_params[:page], limit: pagination_params[:per_page] || 10)
          render_success(data: serialize_vouchers(vouchers), meta: pagy_metadata(@pagy))
        end

        def show
          authorize @voucher, policy_class: ::Restaurants::VoucherPolicy
          render_success(data: serialize_voucher(@voucher))
        end

        def create
          require_restaurant!
          return if performed?
          return unless valid_voucher_datetime_params?

          voucher = @restaurant.vouchers.new(processed_voucher_params)
          authorize voucher, policy_class: ::Restaurants::VoucherPolicy

          if voucher.save
            render_success(data: serialize_voucher(voucher), status: :created)
          else
            render_error(errors: voucher.errors)
          end
        end

        def update
          authorize @voucher, policy_class: ::Restaurants::VoucherPolicy
          return unless valid_voucher_datetime_params?

          Voucher.transaction do
            @voucher.image.purge if voucher_image_param == ""

            if @voucher.update(processed_voucher_params)
              render_success(data: serialize_voucher(@voucher))
            else
              render_error(errors: @voucher.errors)
              raise ActiveRecord::Rollback
            end
          end
        end

        def destroy
          authorize @voucher, policy_class: ::Restaurants::VoucherPolicy
          archive_voucher!(@voucher)
          render_success(data: serialize_voucher(@voucher))
        end

        def bulk_lifecycle
          lifecycle_state = params[:lifecycle_state].to_s
          return render_invalid_lifecycle_state if lifecycle_state.blank? || !%w[active archived].include?(lifecycle_state)

          Voucher.transaction do
            @vouchers.each do |voucher|
              authorize voucher, lifecycle_state == "active" ? :restore? : :destroy?, policy_class: ::Restaurants::VoucherPolicy
              lifecycle_state == "active" ? restore_voucher!(voucher) : archive_voucher!(voucher)
            end
          end

          render_success(data: serialize_vouchers(reload_vouchers(@vouchers)))
        end

        def bulk_visibility
          is_public = ActiveModel::Type::Boolean.new.cast(params[:is_public])
          @vouchers.each { |voucher| authorize voucher, :bulk_toggle_public?, policy_class: ::Restaurants::VoucherPolicy }

          Voucher.transaction do
            @vouchers.update_all(is_public: is_public)
          end

          render_success(data: serialize_vouchers(reload_vouchers(@vouchers)))
        end

        def purge
          authorize @voucher, :force_delete?, policy_class: ::Restaurants::VoucherPolicy
          @voucher.destroy!
          render_success(data: { id: params[:id], purged: true })
        end

        def bulk_purge
          @vouchers.each { |voucher| authorize voucher, :force_delete?, policy_class: ::Restaurants::VoucherPolicy }
          ids = @vouchers.map(&:public_id)

          Voucher.transaction do
            @vouchers.each(&:destroy!)
          end

          render_success(data: ids.map { |id| { id: id, purged: true } })
        end

        private

        def set_voucher
          @voucher = authorized_vouchers_scope.includes(:restaurant).find_by!(public_id: params[:id])
        end

        def set_vouchers_by_ids
          ids = Array(params[:ids]).compact_blank
          return render_error(message: "ids param is required", status: :unprocessable_content) if ids.blank?

          @vouchers = authorized_vouchers_scope.where(public_id: ids)
          missing_ids = ids - @vouchers.map(&:public_id)
          return if missing_ids.empty?

          render_error(errors: missing_ids.map { |id| { code: "not_found", field: "ids", message: "Voucher not found: #{id}" } }, status: :not_found)
        end

        def voucher_params
          p = params.key?(:voucher) ? params.require(:voucher) : params
          p.permit(
            :restaurant_id, :name, :code, :description, :voucher_type, :value,
            :valid_from, :valid_until, :is_limited, :count_limit, :max_redemption,
            :image, :is_public, :lifecycle_state
          )
        end

        def processed_voucher_params
          permitted = voucher_params.except(:restaurant_id)
          if voucher_image_param.respond_to?(:original_filename)
            permitted
          else
            permitted.except(:image)
          end
        end

        def voucher_image_param
          params.key?(:voucher) ? params.dig(:voucher, :image) : params[:image]
        end

        def valid_voucher_datetime_params?
          valid_from = params.key?(:voucher) ? params.dig(:voucher, :valid_from) : params[:valid_from]
          valid_until = params.key?(:voucher) ? params.dig(:voucher, :valid_until) : params[:valid_until]

          validate_iso8601_with_offset!(value: valid_from, field: "valid_from") &&
            validate_iso8601_with_offset!(value: valid_until, field: "valid_until")
        end

        def filter_by_restaurant(scope)
          return scope unless params[:restaurant_id].present?

          require_restaurant!
          return scope if performed?

          scope.where(restaurant_id: @restaurant.id)
        end

        def apply_lifecycle_filter(scope)
          case params[:lifecycle_state]
          when "archived"
            scope.where(lifecycle_state: :archived)
          when "all"
            scope
          else
            scope.where(lifecycle_state: :active)
          end
        end

        def render_invalid_lifecycle_state
          render_error(errors: [ { code: "invalid", field: "lifecycle_state", message: "lifecycle_state must be active or archived" } ], status: :unprocessable_content)
        end

        def reload_vouchers(vouchers)
          Voucher.where(id: vouchers.map(&:id)).includes(:restaurant)
        end
      end
    end
  end
end
