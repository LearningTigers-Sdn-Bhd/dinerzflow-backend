# frozen_string_literal: true

module Api
  module V2
    module Public
      module Pos
        # The menu behind the QR code on a table. The token is the only key a diner has.
        class TablesController < Api::V2::Public::BaseController
          # Requests come through the frontend server, so the table is counted and not the IP address.
          rate_limit to: 10, within: 1.minute, by: -> { params[:token] }, only: :order,
            with: -> { render_error(message: "Too many orders. Please wait a minute.", status: :too_many_requests) }

          rate_limit to: 10, within: 1.minute, by: -> { params[:token] }, only: :pay, name: "pay",
            with: -> { render_error(message: "Too many tries. Please wait a minute.", status: :too_many_requests) }

          before_action :set_table
          around_action { |_, action| Time.use_zone(@restaurant.timezone, &action) }

          rescue_from(::Pos::Error) { |exception| render_error(message: exception.message) }

          def show
            render_table
          end

          def order
            lines = params.permit(lines: [ :item_id, :quantity, :note, { modifiers: [ :group, :option ] } ]).fetch(:lines, []).map(&:to_h)
            service.submit(lines: lines, batch: params[:batch].to_s.first(64))
            render_table(status: :created)
          end

          # Pays the whole bill. The diner gets the address of the payment page.
          def pay
            order = service.open_orders.find { |candidate| candidate.number == params[:order_number].to_i }
            raise ::Pos::Error, "This bill is closed. Please ask our staff." unless order

            render_payment(online_payments.start(order), status: :created)
          end

          def payment
            online = @restaurant.pos_online_payments.joins(:pos_order)
              .find_by!(public_id: params[:id], pos_orders: { table_id: @table.id })
            render_payment(online_payments.refresh(online))
          end

          private

          def online_payments
            @online_payments ||= ::Pos::OnlinePaymentService.new(@restaurant)
          end

          def render_payment(online, status: :ok)
            render_success(status: status, data: {
              id: online.public_id, status: online.status, amount: online.amount, url: online.url,
              receipt_id: (online.pos_order.public_id if online.paid? && online.pos_order.reload.paid?)
            })
          end

          def set_table
            @table = Table.includes(section: :restaurant).find_by(qr_token: params[:token])
            unless @table && ::Pos::GuestOrderService.enabled?(@table)
              return render_error(message: "This QR code is not in use.", status: :not_found)
            end

            @restaurant = @table.section.restaurant
          end

          def service
            @service ||= ::Pos::GuestOrderService.new(@table)
          end

          def render_table(status: :ok)
            orders = service.open_orders.map { |order| order_payload(order) }
            render_success(status: status, data: {
              restaurant_name: @restaurant.name,
              table_number: @table.table_number,
              accepting: service.accepting?,
              opened: orders.any?,
              pay_first: service.pay_first?,
              online_payment: online_payments.enabled?,
              categories: menu,
              orders: orders
            })
          end

          def menu
            pricing = ::Pos::Pricing.new(@restaurant)
            @restaurant.pos_categories.includes(pos_items: { image_attachment: :blob }).order(:position, :id).filter_map do |category|
              next unless category.on_now?

              items = category.pos_items.select(&:is_available).sort_by { |item| item.name.downcase }
              next if items.empty?

              {
                id: category.id, name: category.name, translations: category.translations,
                items: Api::V2::Pos::ItemSerializer.new(items, params: { base_url: request.base_url, guest: true, pricing: pricing }).serializable_hash
              }
            end
          end

          def order_payload(order)
            {
              number: order.number, total: order.total, balance: order.balance,
              lines: order.pos_order_lines.reject(&:voided?).map do |line|
                {
                  id: line.id, name: line.name, quantity: line.quantity, total: line.total, status: line.status,
                  modifiers: line.modifiers.map { |modifier| modifier["option"] }
                }
              end
            }
          end
        end
      end
    end
  end
end
