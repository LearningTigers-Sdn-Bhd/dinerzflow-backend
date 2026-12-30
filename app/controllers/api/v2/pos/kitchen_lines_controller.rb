# frozen_string_literal: true

module Api
  module V2
    module Pos
      class KitchenLinesController < BaseController
        # Restaurants that do not bump tickets would otherwise pile them up forever.
        TICKET_AGE = 12.hours
        SERVED_AGE = 30.minutes
        SERVED_LIMIT = 20

        # With the dishes that were voided while the kitchen had them, until the kitchen confirms.
        def index
          lines = kitchen_lines.where(status: [ :sent, :ready ]).or(kitchen_lines.where(void_alert: true))
          render_lines(lines.where(sent_at: TICKET_AGE.ago..).order(:sent_at, :id))
        end

        # The kitchen has seen that this dish is voided.
        def dismiss
          line = kitchen_lines.find(params[:id])
          line.update!(void_alert: false)
          render_success(data: KitchenLineSerializer.new(line).serializable_hash)
        end

        # What was just served, so a wrong tap can be undone.
        def served
          render_lines(kitchen_lines.served.where(updated_at: SERVED_AGE.ago..).order(updated_at: :desc, id: :desc).limit(SERVED_LIMIT))
        end

        def update
          unless %w[sent ready served].include?(params[:status])
            return render_error(message: "status must be sent, ready or served")
          end

          line = kitchen_lines.find(params[:id])
          line.with_lock do
            raise ::Pos::Error, "This item is not in the kitchen." if line.draft? || line.voided?

            line.update!(status: params[:status])
          end
          render_success(data: KitchenLineSerializer.new(line).serializable_hash)
        end

        private

        def render_lines(lines)
          lines = lines.includes(pos_order: :table, pos_item: :pos_category)
          render_success(data: KitchenLineSerializer.new(lines).serializable_hash)
        end

        def kitchen_lines
          PosOrderLine.joins(:pos_order).where(pos_orders: { restaurant_id: @restaurant.id }).readonly(false)
        end
      end
    end
  end
end
