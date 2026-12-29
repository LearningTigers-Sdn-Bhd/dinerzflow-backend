# frozen_string_literal: true

module Pos
  # Orders sent by diners from the QR code on their table.
  class GuestOrderService
    MAX_LINES = 30
    MAX_QUANTITY = 20
    # Keeps a prankster from flooding a bill before staff notice.
    MAX_WAITING_LINES = 60

    def self.enabled?(table)
      restaurant = table.section.restaurant
      restaurant.active? && restaurant.kept? && OrderService.config_for(restaurant).qr_ordering
    end

    def initialize(table)
      @table = table
      @restaurant = table.section.restaurant
    end

    def accepting?
      !@table.maintenance_status && @restaurant.pos_shifts.open.exists?
    end

    def open_orders
      @restaurant.pos_orders.open.where(table: @table).includes(:pos_order_lines, :pos_payments).order(:id)
    end

    # batch is made by the diner's phone, so a retry does not order twice.
    def submit(lines:, batch:)
      raise Error, "batch is required." if batch.blank?
      raise Error, "Choose at least one dish." if lines.empty?
      raise Error, "Send at most #{MAX_LINES} dishes at a time." if lines.size > MAX_LINES

      # The lock stops two phones at one table from opening two bills.
      @table.with_lock do
        next if PosOrderLine.joins(:pos_order).exists?(guest_batch: batch, pos_orders: { restaurant_id: @restaurant.id })
        raise Error, "The kitchen is not taking orders right now. Please ask our staff." unless accepting?

        order = open_orders.last ||
          OrderService.create(restaurant: @restaurant, user: nil, order_type: "dine_in", table: @table)
        if order.pos_order_lines.count { |line| line.draft? && line.from_guest } + lines.size > MAX_WAITING_LINES
          raise Error, "Please wait until our staff confirm your earlier order."
        end

        add(order, lines, batch)
      end
    end

    private

    def add(order, lines, batch)
      service = OrderService.new(order, user: nil)
      lines.each do |line|
        quantity = line["quantity"].to_i
        raise Error, "Choose between 1 and #{MAX_QUANTITY} of each dish." unless quantity.between?(1, MAX_QUANTITY)

        service.add_line(
          item: @restaurant.pos_items.find(line["item_id"]), quantity: quantity, modifiers: line["modifiers"] || [],
          note: line["note"].to_s.first(200), guest_batch: batch
        )
      end
      service.fire(guest_batch: batch) if OrderService.config_for(@restaurant).qr_auto_accept
    end
  end
end
