# frozen_string_literal: true

module Pos
  # Records a sale that a till made without internet. The customer has paid and left, so the prices and rates
  # are the ones on the receipt, sold-out dishes are allowed, and nothing goes to the kitchen screen.
  class OfflineSaleService
    MAX_LINES = 200
    MAX_AGE = 14.days
    # How far the clock of a till may be wrong.
    CLOCK_ERROR = 15.minutes
    NO_SHIFT = "No shift was open at the time, so the money is in the shift of now"
    TWO_SHIFTS = "Sold just after a shift was closed, so check which shift has the money"
    WRONG_CLOCK = "The clock of the till was wrong, so check which shift has the money"

    def initialize(restaurant, user:)
      @restaurant = restaurant
      @user = user
    end

    # Sending the same sale again returns the order that is already there.
    def call(sale)
      raise Error, "The sale needs an id." unless sale["id"].to_s.match?(/\A\h{8}(-\h{4}){3}-\h{12}\z/)

      existing(sale) || record(sale)
    rescue ActiveRecord::RecordNotUnique
      existing(sale) || raise
    end

    private

    def existing(sale)
      @restaurant.pos_orders.find_by(offline_id: sale["id"])
    end

    def record(sale)
      lines = sale["lines"].to_a
      raise Error, "The sale has no items." if lines.empty?
      raise Error, "The sale has more than #{MAX_LINES} items." if lines.size > MAX_LINES

      raise Error, "Only the gateway can record an online payment." if sale["payment_method"].to_s == "online"

      sold_at = time_of(sale["sold_at"])
      PosOrder.transaction do
        order = OrderService.create(restaurant: @restaurant, user: @user, order_type: sale["order_type"], at: sold_at)
        pricing = Pricing.new(@restaurant, at: sold_at)
        # What the menu asks for the same dishes, to compare.
        menu = order.dup
        config = OrderService.config_for(@restaurant)
        order.assign_attributes(service_charge_rate: sale["service_charge_rate"], tax_rate: sale["tax_rate"])
        order.validate!
        changed = lines.filter_map do |line|
          sold = add_line(order, line)
          price = menu_price(sold, pricing)
          menu.pos_order_lines.build(name: sold.name, quantity: sold.quantity, unit_price: price || [ lowest_price(sold.pos_item, pricing), sold.unit_price ].max)
          next sold.name unless price == sold.unit_price

          # A cheap dish under the name of a dear one has the right price for the wrong food.
          "#{sold.name} sold as #{sold.pos_item.name}" unless sold.name == sold.pos_item.name
        end
        order.pos_order_lines.reset
        order.recalculate
        menu.recalculate
        raise Error, "The total does not match the items." unless order.total == Money.parse(sale["total"], "Total")

        shift, doubt = shift_of(sale, sold_at)
        order.update!(offline_id: sale["id"], note: note_for(sale, changed, shift, doubt))
        log_differences(order, menu, sale, changed, config, doubt)
        take_payment(order, sale, sold_at, shift)
        order
      end
    end

    def add_line(order, line)
      order.pos_order_lines.create!(
        pos_item: @restaurant.pos_items.find_by(id: line["item_id"]), name: line["name"], quantity: line["quantity"],
        unit_price: Money.parse(line["unit_price"], "Price"), note: line["note"].presence,
        modifiers: line["modifiers"].to_a.map { |modifier| modifier.slice("group", "option", "price") }
      )
    end

    # Nil when the till could not have sold this: no such dish or option, or a choice that the dish needs is missing.
    # Without a promotion is fine too: the till may not know it yet.
    def menu_price(line, pricing)
      return unless line.pos_item

      extras = line.pos_item.resolve_modifiers(line.modifiers).sum(BigDecimal("0")) { |modifier| BigDecimal(modifier["price"].to_s) }
      now = pricing.price_of(line.pos_item) + extras
      line.unit_price == line.pos_item.price + extras ? line.unit_price : now
    rescue Error
      nil
    end

    # The least that this dish costs, with the cheapest of the options that it needs.
    def lowest_price(item, pricing)
      return 0 unless item

      pricing.price_of(item) + item.modifier_groups.sum(BigDecimal("0")) do |group|
        group["options"].map { |option| BigDecimal(option["price"].to_s) }.min(group["min"]).sum
      end
    end

    def note_for(sale, changed, shift, doubt)
      [
        "Sold offline, receipt #{sale["receipt"]}", ("Sold by #{sale["sold_by"].to_s.first(100)}" if sale["sold_by"].present?),
        sale["note"].presence, ("Not as on the menu: #{changed.join(", ")}" if changed.any?),
        ("Added after the shift was closed" if shift && !shift.open?), doubt
      ].compact.join(". ")
    end

    # The customer has paid, so refusing the sale would only hide it. Managers see every difference in the reports.
    def log_differences(order, menu, sale, changed, config, doubt)
      rates = { "service charge" => [ order.service_charge_rate, order.takeaway? ? 0 : config.service_charge_rate ],
                "tax" => [ order.tax_rate, config.tax_rate ] }.reject { |_, (charged, expected)| charged == expected.to_d }
      return if rates.empty? && changed.empty? && doubt.nil?

      detail = changed + rates.map { |name, (charged, expected)| "#{name} #{charged.to_s("F")}% instead of #{expected.to_d.to_s("F")}%" }
      detail.unshift(doubt) if doubt
      @restaurant.pos_audit_logs.create!(
        pos_order: order, user: @user, action: :offline_price, detail: detail.join(", ").first(250),
        amount: menu.total - order.total, reason: "Receipt #{sale["receipt"]}"
      )
    end

    # The drawer that got the cash, whose shift may be closed by now, and why that may be wrong.
    # The till says which shift it had, because its clock can be wrong. That shift had started, or the till would not know it.
    # But the till may have been without internet since, so it can be over, and then the time decides.
    def shift_of(sale, sold_at)
      shifts = @restaurant.pos_shifts
      shifts = shifts.where(pos_register_id: sale["register_id"]) if sale["register_id"].present?
      known = shifts.lock.find_by(id: sale["shift_id"]) if sale["shift_id"].present?
      if known && (known.open? || sold_at <= known.closed_at)
        return [ known, (WRONG_CLOCK if sold_at < known.created_at - CLOCK_ERROR) ]
      end

      matching = shifts.where(created_at: ..sold_at).merge(PosShift.where(closed_at: nil).or(PosShift.where(closed_at: sold_at..))).lock.to_a
      just_closed = known && sold_at <= known.closed_at + CLOCK_ERROR
      return [ matching.first, (TWO_SHIFTS if just_closed) ] if matching.one?

      just_closed ? [ known, nil ] : [ nil, NO_SHIFT ]
    end

    def take_payment(order, sale, sold_at, shift)
      OrderService.new(order, user: @user).pay(
        payment_method: sale["payment_method"], amount: order.total, tendered: sale["tendered"].presence,
        register_id: sale["register_id"], idempotency_key: sale["id"], shift: shift, cash_rounding: rounded?(order, sale)
      )
      # The cash was in the drawer when they counted it, so the closed shift expected it.
      cash = order.pos_payments.reset.select(&:cash?).sum { |payment| payment.amount + payment.rounding }
      shift.update!(expected_cash: shift.expected_cash + cash) if shift&.expected_cash
      order.pos_order_lines.update_all(status: :served, sent_at: sold_at)
      order.pos_payments.update_all(created_at: sold_at)
      order.update!(closed_at: sold_at)
      order.pos_order_lines.reset
      order.pos_payments.reset
    end

    # Whether the till rounded the cash. Nil for a till that does not say, then the setting of today counts.
    def rounded?(order, sale)
      return if sale["rounding"].blank? || sale["payment_method"] != "cash"

      rounding = BigDecimal(sale["rounding"].to_s, exception: false)
      possible = Money.round_cash(order.total) - order.total
      raise Error, "The cash rounding does not match the total." unless [ BigDecimal("0"), possible ].include?(rounding)

      !rounding.zero?
    end

    # The clock of a till can be wrong, but a sale is never in the future.
    def time_of(value)
      sold_at = Time.iso8601(value.to_s)
      raise Error, "This sale is too old to record." if sold_at < MAX_AGE.ago

      [ sold_at, Time.current ].min
    rescue ArgumentError
      raise Error, "sold_at must be a time."
    end
  end
end
