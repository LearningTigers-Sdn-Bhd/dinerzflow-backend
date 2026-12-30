# frozen_string_literal: true

module Pos
  # Orders sent by diners from the QR code on their table.
  class GuestOrderService
    MAX_LINES = 30
    MAX_QUANTITY = 20
    # Keeps a prankster from flooding a bill, also when orders go straight to the kitchen. Staff can still add more.
    MAX_PORTIONS_PER_BILL = 100

    def self.enabled?(table)
      restaurant = table.section.restaurant
      restaurant.active? && restaurant.kept? && OrderService.config_for(restaurant).qr_ordering
    end

    def initialize(table)
      @table = table
      @restaurant = table.section.restaurant
    end

    def pay_first?
      OrderService.config_for(@restaurant).qr_pay_first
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

      # The same dish may be on several lines, with other options or notes.
      portions = lines.group_by { |line| line["item_id"].to_s }.transform_values { |same| same.sum { |line| line["quantity"].to_i } }
      if lines.any? { |line| line["quantity"].to_i < 1 } || portions.values.max > MAX_QUANTITY
        raise Error, "Choose between 1 and #{MAX_QUANTITY} of each dish."
      end

      # The lock stops a phone that sends twice from ordering twice.
      @table.with_lock do
        next if PosOrderLine.joins(:pos_order).exists?(guest_batch: batch, pos_orders: { restaurant_id: @restaurant.id })
        raise Error, "The kitchen is not taking orders right now. Please ask our staff." unless accepting?

        # The code never changes, so a photo of it works anywhere. Staff open the bill when they see the guests.
        order = open_orders.last
        raise Error, "Please ask our staff to open your table first." unless order

        ordered = order.pos_order_lines.select { |line| line.from_guest && !line.voided? }.sum(&:quantity)
        if ordered + portions.values.sum > MAX_PORTIONS_PER_BILL
          raise Error, "This is a big order. Please ask our staff to add the rest."
        end

        add(order, lines, batch)
      end
    end

    private

    def add(order, lines, batch)
      service = OrderService.new(order, user: nil)
      lines.each do |line|
        item = @restaurant.pos_items.find(line["item_id"])
        raise Error, "#{item.name} is not served at this time." unless item.pos_category.on_now?

        service.add_line(
          item: item, quantity: line["quantity"].to_i, modifiers: line["modifiers"] || [],
          note: line["note"].to_s.first(200), guest_batch: batch
        )
      end
      service.fire(guest_batch: batch) if !pay_first? && OrderService.config_for(@restaurant).qr_auto_accept
    end
  end
end
