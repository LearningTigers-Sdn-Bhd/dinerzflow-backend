# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Vouchers
        class VouchersController < BaseController
          auth_mode :jwt_or_api_key
          before_action :set_restaurant
          before_action :set_voucher, only: [ :show, :update, :destroy, :restore, :force_delete ]
          before_action :set_vouchers_by_ids, only: [ :bulk_archive, :bulk_restore, :bulk_force_delete, :bulk_toggle_public ]

          def index
            authorize Voucher, policy_class: ::Restaurants::VoucherPolicy

            # Use Policy Scope
            scope = policy_scope(@restaurant.vouchers, policy_scope_class: ::Restaurants::VoucherPolicy::Scope)

            # Filtering
            if params[:q].present?
              scope = scope.where("name ILIKE :q OR code ILIKE :q", q: "%#{params[:q]}%")
            end

            # Visibility Filter
            if params[:status] == "archived"
              scope = scope.discarded
            elsif params[:status] == "all"
              # no filter — include both kept and discarded
            else
              scope = scope.kept
            end

            # Activity Filter
            if params[:active_status] == "active"
              scope = scope.where(active_status: true)
            elsif params[:active_status] == "inactive"
              scope = scope.where(active_status: false)
            end

            # Sorting
            scope = apply_sort(scope, permitted: %w[created_at updated_at name code valid_from valid_until])

            # Pagination
            @pagy, @vouchers = pagy(scope, page: pagination_params[:page], limit: pagination_params[:per_page] || 10)

            render_success(
              data: @vouchers.map { |v| voucher_payload(v) },
              meta: pagy_metadata(@pagy)
            )
          end

          def show
            authorize @voucher, policy_class: ::Restaurants::VoucherPolicy
            render_success(data: voucher_payload(@voucher))
          end

          def create
            unless valid_voucher_datetime_params?
              return
            end

            @voucher = @restaurant.vouchers.new(processed_voucher_params)
            authorize @voucher, policy_class: ::Restaurants::VoucherPolicy

            if @voucher.save
              render_success(data: voucher_payload(@voucher), status: :created)
            else
              render_error(errors: @voucher.errors.full_messages)
            end
          end

          def update
            authorize @voucher, policy_class: ::Restaurants::VoucherPolicy

            unless valid_voucher_datetime_params?
              return
            end

            # Handle image purging if explicit empty string is sent
            if params.dig(:voucher, :image) == ""
              @voucher.image.purge
            end

            if @voucher.update(processed_voucher_params)
              render_success(data: voucher_payload(@voucher))
            else
              render_error(errors: @voucher.errors.full_messages)
            end
          end

          def destroy
            authorize @voucher, policy_class: ::Restaurants::VoucherPolicy
            if @voucher.discard
              render_success(message: "Voucher archived successfully")
            else
              render_error(errors: @voucher.errors.full_messages)
            end
          end

          def restore
            authorize @voucher, policy_class: ::Restaurants::VoucherPolicy
            if @voucher.undiscard
              render_success(message: "Voucher restored successfully", data: voucher_payload(@voucher))
            else
              render_error(errors: @voucher.errors.full_messages)
            end
          end

          def force_delete
            authorize @voucher, policy_class: ::Restaurants::VoucherPolicy
            @voucher.destroy!
            render_success(message: "Voucher permanently deleted")
          end

          def ownership
            authorize @restaurant.vouchers.new, :ownership?, policy_class: ::Restaurants::VoucherPolicy

            voucher_ids = Array(params[:voucher_ids])
            vouchers = @restaurant.vouchers.where(public_id: voucher_ids)

            # Build a map: customer.public_id => [voucher.code, ...]
            # Only include rows where the customer already owns one of the requested vouchers
            rows = CustomerVoucher
              .joins(:customer, :voucher)
              .where(voucher: vouchers)
              .pluck("customers.public_id", "vouchers.code")

            ownership = rows.each_with_object({}) do |(customer_public_id, voucher_code), hash|
              hash[customer_public_id] ||= []
              hash[customer_public_id] << voucher_code
            end

            render_success(data: { ownership: ownership })
          end

          def bulk_archive
            @vouchers.each { |v| authorize v, policy_class: ::Restaurants::VoucherPolicy }
            Voucher.transaction do
              @vouchers.each(&:discard!)
            end
            render_success(message: "#{@vouchers.size} voucher(s) archived successfully")
          rescue ActiveRecord::RecordInvalid => e
            render_error(errors: [ e.message ])
          end

          def bulk_restore
            @vouchers.each { |v| authorize v, :restore?, policy_class: ::Restaurants::VoucherPolicy }
            Voucher.transaction do
              @vouchers.each(&:undiscard!)
            end
            render_success(message: "#{@vouchers.size} voucher(s) restored successfully")
          rescue ActiveRecord::RecordInvalid => e
            render_error(errors: [ e.message ])
          end

          def bulk_toggle_public
            @vouchers.each { |v| authorize v, :bulk_toggle_public?, policy_class: ::Restaurants::VoucherPolicy }
            is_public = ActiveModel::Type::Boolean.new.cast(params[:is_public])

            Voucher.transaction do
              @vouchers.update_all(is_public: is_public)
            end
            render_success(message: "#{@vouchers.size} voucher(s) updated successfully")
          rescue ActiveRecord::RecordInvalid => e
            render_error(errors: [ e.message ])
          end

          def bulk_force_delete
            @vouchers.each { |v| authorize v, :force_delete?, policy_class: ::Restaurants::VoucherPolicy }
            Voucher.transaction do
              @vouchers.each(&:destroy!)
            end
            render_success(message: "#{@vouchers.size} voucher(s) permanently deleted")
          end

          private

          def set_voucher
            @voucher = @restaurant.vouchers.find_by(public_id: params[:id]) ||
                       @restaurant.vouchers.find_by(id: params[:id])

            render_error(message: "Voucher not found", status: :not_found) unless @voucher
          end

          def set_vouchers_by_ids
            ids = Array(params[:ids])
            if ids.blank?
              render_error(message: "ids param is required", status: :unprocessable_content)
              return
            end
            @vouchers = @restaurant.vouchers.where(public_id: ids)
            missing = ids - @vouchers.map(&:public_id)
            if missing.any?
              render_error(message: "Vouchers not found: #{missing.join(', ')}", status: :not_found) and return
            end
          end

          def voucher_params
            params.require(:voucher).permit(
              :name, :code, :description, :voucher_type, :value,
              :active_status, :valid_from, :valid_until,
              :is_limited, :count_limit, :max_redemption,
              :image, :is_public
            )
          end

          def processed_voucher_params
            p = voucher_params
            if params.dig(:voucher, :image).is_a?(ActionDispatch::Http::UploadedFile)
              p
            else
              p.except(:image)
            end
          end

          def voucher_payload(voucher)
            distributed = CustomerVoucher.where(voucher_id: voucher.id).count
            available   = if voucher.is_limited? && voucher.count_limit
                            [ voucher.count_limit - distributed, 0 ].max
            end

            {
              id: voucher.id,
              public_id: voucher.public_id,
              name: voucher.name,
              code: voucher.code,
              description: voucher.description,
              voucher_type: voucher.voucher_type,
              value: voucher.value,
              active_status: voucher.active_status,
              valid_from: voucher.valid_from&.utc&.iso8601,
              valid_until: voucher.valid_until&.utc&.iso8601,
              is_limited: voucher.is_limited,
              count_limit: voucher.count_limit,
              distributed_count: distributed,
              available_count: available,
              max_redemption: voucher.max_redemption,
              is_public: voucher.is_public,
              deleted_at: voucher.deleted_at&.utc&.iso8601,
              created_at: voucher.created_at&.utc&.iso8601,
              updated_at: voucher.updated_at&.utc&.iso8601,
              image_url: voucher.image.attached? ? rails_blob_url(voucher.image, host: request.base_url) : nil
            }
          end

          def valid_voucher_datetime_params?
            validate_iso8601_with_offset!(value: params.dig(:voucher, :valid_from), field: "voucher[valid_from]") &&
              validate_iso8601_with_offset!(value: params.dig(:voucher, :valid_until), field: "voucher[valid_until]")
          end
        end
      end
    end
  end
end
