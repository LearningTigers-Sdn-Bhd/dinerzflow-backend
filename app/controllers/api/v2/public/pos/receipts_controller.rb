# frozen_string_literal: true

module Api
  module V2
    module Public
      module Pos
        # A digital receipt. Whoever holds the link or the printed QR code may read it and claim the e-invoice.
        class ReceiptsController < Api::V2::Public::BaseController
          rate_limit to: 5, within: 1.hour, by: -> { params[:id] }, only: :einvoice,
            with: -> { render_error(message: "Too many tries. Please ask our staff.", status: :too_many_requests) }

          before_action :set_order

          rescue_from(::Pos::Error) { |exception| render_error(message: exception.message) }

          def show
            render_receipt
          end

          def einvoice
            raise ::Pos::Error, "The month of this receipt has ended. Please ask our staff." unless claimable?

            service.issue(@order, params.permit(buyer: ::Pos::Einvoicing::Service::BUYER_FIELDS).fetch(:buyer, {}))
            render_receipt(status: :created)
          end

          private

          def set_order
            @order = PosOrder.paid.find_by!(public_id: params[:id])
            @restaurant = @order.restaurant
          end

          def service
            @service ||= ::Pos::Einvoicing::Service.new(@restaurant)
          end

          def claimable?
            now = Time.current.in_time_zone(@restaurant.timezone)
            service.enabled? && @order.pos_einvoice.nil? && @order.net_paid.positive? &&
              @order.closed_at.in_time_zone(@restaurant.timezone).beginning_of_month == now.beginning_of_month
          end

          # No customer, staff or payment reference: the paper may be left on the table.
          def render_receipt(status: :ok)
            @order.reload
            receipt = Api::V2::Pos::OrderSerializer.new(@order).serializable_hash.with_indifferent_access
              .except(:customer, :voucher_code, :discount_reason, :note, :void_reason, :applied_keys)
            receipt[:payments].each { |payment| payment.except!(:reference, :reason) }
            # Voided dishes, their reasons and kitchen notes are for staff only.
            receipt[:lines] = receipt[:lines].reject { |line| line[:status] == "voided" }
              .map { |line| line.slice(:id, :name, :unit_price, :quantity, :modifiers, :total) }
            receipt[:einvoice]&.except!(:error)
            # The monthly document lists the sales of other customers too.
            receipt[:einvoice] = nil unless @order.pos_einvoice&.individual?
            # The last try, if LHDN rejected it.
            rejected = @restaurant.pos_einvoices.individual.where(pos_order: @order).order(:id).last
            render_success(status: status, data: {
              restaurant_name: @restaurant.name, timezone: @restaurant.timezone, order: receipt, can_claim_einvoice: claimable?,
              rejection: (rejected.error if rejected&.status_invalid?)
            })
          end
        end
      end
    end
  end
end
