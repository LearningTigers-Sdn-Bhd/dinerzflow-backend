# frozen_string_literal: true

module Api
  module V2
    module Pos
      class KitchenLinesController < BaseController
        # Restaurants that do not bump tickets would otherwise pile them up forever.
        TICKET_AGE = 12.hours

        def index
          lines = kitchen_lines.where(status: [ :sent, :ready ], sent_at: TICKET_AGE.ago..)
                               .includes(pos_order: :table).order(:sent_at, :id)
          render_success(data: KitchenLineSerializer.new(lines).serializable_hash)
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

        def kitchen_lines
          PosOrderLine.joins(:pos_order).where(pos_orders: { restaurant_id: @restaurant.id }).readonly(false)
        end
      end
    end
  end
end
