module Api
  module V1
    module Restaurants
      class VouchersController < BaseController
        before_action :set_restaurant
        before_action :set_voucher, only: [:show, :update, :destroy, :restore, :force_delete]

        def index
          authorize Voucher, policy_class: ::Restaurants::VoucherPolicy
          
          # Use Policy Scope
          scope = policy_scope(@restaurant.vouchers, policy_scope_class: ::Restaurants::VoucherPolicy::Scope)
          
          # Filtering
          if params[:q].present?
            scope = scope.where("name ILIKE :q OR code ILIKE :q", q: "%#{params[:q]}%")
          end
          
          # Visibility Filter
          if params[:status] == 'archived'
            scope = scope.where.not(deleted_at: nil)
          elsif params[:status] == 'all'
            # No filter on deleted_at
          else
            scope = scope.where(deleted_at: nil)
          end

          # Activity Filter
          if params[:active_status] == 'active'
            scope = scope.where(active_status: true)
          elsif params[:active_status] == 'inactive'
            scope = scope.where(active_status: false)
          end

          # Sorting
          sort_by = params[:sort_by] || 'created_at'
          sort_order = params[:sort_order] || 'desc'
          scope = scope.order(sort_by => sort_order)

          # Pagination
          @pagy, @vouchers = pagy(scope, limit: params[:per_page] || 10)
          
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
          @voucher = @restaurant.vouchers.new(voucher_params)
          authorize @voucher, policy_class: ::Restaurants::VoucherPolicy
          
          if @voucher.save
            render_success(data: voucher_payload(@voucher), status: :created)
          else
            render_error(errors: @voucher.errors.full_messages)
          end
        end

        def update
          authorize @voucher, policy_class: ::Restaurants::VoucherPolicy
          if @voucher.update(voucher_params)
            render_success(data: voucher_payload(@voucher))
          else
            render_error(errors: @voucher.errors.full_messages)
          end
        end

        def destroy
          authorize @voucher, policy_class: ::Restaurants::VoucherPolicy
          if @voucher.update(deleted_at: Time.current)
            render_success(message: "Voucher archived successfully")
          else
            render_error(errors: @voucher.errors.full_messages)
          end
        end

        def restore
          authorize @voucher, policy_class: ::Restaurants::VoucherPolicy
          if @voucher.update(deleted_at: nil)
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

        private

        def set_restaurant
          @restaurant = Restaurant.find_by(public_id: params[:restaurant_id]) ||
                        Restaurant.find_by(id: params[:restaurant_id])

          render_error(message: "Restaurant not found", status: :not_found) unless @restaurant
        end

        def set_voucher
          @voucher = @restaurant.vouchers.find_by(public_id: params[:id]) ||
                     @restaurant.vouchers.find_by(id: params[:id])

          render_error(message: "Voucher not found", status: :not_found) unless @voucher
        end

        def voucher_params
          params.require(:voucher).permit(
            :name, :code, :description, :voucher_type, :value, 
            :active_status, :valid_from, :valid_until, 
            :is_limited, :count_limit, :max_redemption
          )
        end

        def voucher_payload(voucher)
          {
            id: voucher.id,
            public_id: voucher.public_id,
            name: voucher.name,
            code: voucher.code,
            description: voucher.description,
            voucher_type: voucher.voucher_type,
            value: voucher.value,
            active_status: voucher.active_status,
            valid_from: voucher.valid_from,
            valid_until: voucher.valid_until,
            is_limited: voucher.is_limited,
            count_limit: voucher.count_limit,
            max_redemption: voucher.max_redemption,
            deleted_at: voucher.deleted_at,
            created_at: voucher.created_at,
            updated_at: voucher.updated_at
          }
        end
      end
    end
  end
end
