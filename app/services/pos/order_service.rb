# frozen_string_literal: true

module Pos
  # Every change to an order goes through here: it locks the order row, applies the change and recalculates the bill.
  class OrderService
    # Sales after midnight still belong to the evening before.
    DAY_STARTS_AT = 4.hours

    def self.create(restaurant:, user:, order_type:, table: nil, guests: nil, note: nil, at: Time.current,
                    reuse_empty: false)
      config = config_for(restaurant)
      business_date = (at.in_time_zone(restaurant.timezone) - DAY_STARTS_AT).to_date

      restaurant.transaction do
        # Serialises order numbering per restaurant.
        Restaurant.lock("FOR NO KEY UPDATE").find(restaurant.id)
        # For opening a table: a double tap, or two tills at once, must not leave one party with two bills.
        if reuse_empty && table
          empty = restaurant.pos_orders.open.where(table: table, customer_id: nil, discount_type: nil)
                            .where.missing(:pos_order_lines).order(:id).first
        end
        empty || restaurant.pos_orders.create!(
          opened_by: user,
          number: restaurant.pos_orders.maximum(:number).to_i + 1,
          created_at: at,
          business_date: business_date,
          daily_number: restaurant.pos_orders.where(business_date: business_date).maximum(:daily_number).to_i + 1,
          order_type: order_type,
          table: table,
          guests: guests || 1,
          note: note,
          service_charge_rate: order_type.to_s == "takeaway" ? 0 : config.service_charge_rate,
          tax_rate: config.tax_rate
        )
      end
    end

    def self.config_for(restaurant)
      restaurant.enabled_restaurant_features.find_by(feature: :native_pos)&.feature_config || Features::NativePosConfig.new({})
    end

    def self.check_refund!(payment, amount)
      refundable = payment.amount - PosPayment.where(refund_of_id: payment.id).sum(:amount)
      raise Error, "Refund must be more than zero." if amount.zero?
      raise Error, "Only #{format("%.2f", refundable)} is left to refund on this payment." if amount > refundable
    end

    def initialize(order, user:, manager: false)
      @order = order
      @user = user
      @manager = manager
    end

    def update(attributes)
      change { order.update!(attributes) }
    end

    # The same idempotency_key adds the dish once, however often it is sent.
    def add_line(item:, quantity: 1, modifiers: [], note: nil, guest_batch: nil, idempotency_key: nil)
      raise Error, "#{item.name} is sold out." unless item.is_available

      quantity = quantity.to_i
      raise Error, "Quantity must be at least 1." unless quantity.positive?

      chosen = item.resolve_modifiers(modifiers)
      pricing = Pricing.new(order.restaurant)
      attributes = {
        pos_item_id: item.id,
        name: item.name,
        unit_price: pricing.price_of(item) + chosen.sum(BigDecimal("0")) { |modifier| BigDecimal(modifier["price"].to_s) },
        modifiers: chosen,
        note: note.presence,
        guest_batch: guest_batch,
        promotion: pricing.promotion_for(item)&.name
      }

      change do
        next if repeated?(idempotency_key)

        same = order.pos_order_lines.draft.detect { |line| attributes.all? { |key, value| line[key] == value } }
        if same
          same.update!(quantity: same.quantity + quantity)
        else
          order.pos_order_lines.create!(attributes.merge(quantity: quantity))
        end
      end
    end

    # Something that is not on the menu. Staff set the price, so only a manager may.
    def add_open_line(name:, price:, quantity: 1, note: nil, idempotency_key: nil)
      require_manager!
      name = name.to_s.strip
      quantity = quantity.to_i
      price = Money.parse(price, "Price")
      raise Error, "Give the item a name of up to 100 letters." unless name.length.between?(1, 100)
      raise Error, "Price must be more than zero." if price.zero?
      raise Error, "Quantity must be at least 1." unless quantity.positive?

      change do
        next if repeated?(idempotency_key)

        line = order.pos_order_lines.create!(name: name, unit_price: price, quantity: quantity, note: note.presence)
        log(:open_item, detail: describe(line), amount: line.total)
      end
    end

    def update_line(line_id, attributes)
      change do
        line = order.pos_order_lines.find(line_id)
        raise Error, "This item is already in the kitchen. Void it instead." unless line.draft?

        line.update!(attributes)
      end
    end

    # restock puts the ingredients back, for a dish that was never cooked.
    def remove_line(line_id, reason: nil, restock: false)
      change do
        line = order.pos_order_lines.find(line_id)
        if line.draft?
          line.destroy!
        elsif line.voided?
          raise Error, "This item is already voided."
        else
          require_manager!
          line.update!(status: :voided, void_reason: require_reason!(reason), void_alert: line.sent? || line.ready?)
          log(:void_item, detail: describe(line), amount: line.total, reason: reason)
          StockService.return_line(line, user: user) if restock
        end
      end
    end

    # With guest_batch, sends only what that diner ordered and not what staff are still typing.
    def fire(guest_batch: nil, line_ids: nil)
      change do
        drafts = order.pos_order_lines.draft
        drafts = drafts.where(guest_batch: guest_batch) if guest_batch
        drafts = drafts.where(id: line_ids) if line_ids
        # Payment sends these, in settle.
        if self.class.config_for(order.restaurant).qr_pay_first && drafts.where.not(guest_batch: nil).exists?
          drafts = drafts.where(guest_batch: nil)
          raise Error, "Take payment first. QR orders go to the kitchen once they are paid." if drafts.empty?
        end
        raise Error, "There are no new items to send." if fire_lines(drafts).zero?
      end
    end

    def split(selections)
      change do
        raise Error, "Refund the payments before you split this bill." if order.net_paid.positive?
        raise Error, "Remove the discount before you split this bill." if order.discount_type

        ids = selections.map { |selection| selection["id"].to_i }
        raise Error, "Choose the items to move." if ids.empty? || ids.uniq.size != ids.size

        target = self.class.create(
          restaurant: order.restaurant, user: user, order_type: order.order_type, table: order.table
        )
        target.update!(service_charge_rate: order.service_charge_rate, tax_rate: order.tax_rate)
        selections.each { |selection| move_line(selection, target) }
        raise Error, "Leave at least one item on the original bill." if order.pos_order_lines.reload.all?(&:voided?)

        target.pos_order_lines.reset
        target.recalculate
        target.save!
        target
      end
    end

    # Moves everything on the other bill to this one, and closes the other.
    def merge(other)
      raise Error, "Choose another bill." if other.id == order.id

      order.transaction do
        # Always the same lock order, so two tills merging the same bills cannot block each other.
        PosOrder.where(id: [ order.id, other.id ]).order(:id).lock.load
        other.reload
        raise Error, "Order ##{other.number} is already #{other.status}." unless other.open?
        raise Error, "Order ##{other.number} has payments. Refund them before you merge." if other.net_paid.positive?
        [ other, order.reload ].each do |bill|
          raise Error, "Remove the discount on order ##{bill.number} before you merge." if bill.discount_type
        end
        # One bill has one set of rates, so the other dishes would silently get dearer or cheaper.
        if [ other.service_charge_rate, other.tax_rate ] != [ order.service_charge_rate, order.tax_rate ]
          raise Error, "These bills have a different service charge or tax, such as takeaway and dine-in. Pay them separately."
        end

        change do
          other.pos_order_lines.update_all(pos_order_id: order.id, updated_at: Time.current)
          order.update!(guests: [ order.guests + other.guests, 999 ].min, customer: order.customer || other.customer)
        end
        other.pos_order_lines.reset
        other.recalculate
        other.update!(status: :voided, void_reason: "Merged into order ##{order.number}", closed_at: Time.current)
        log(:merge, detail: "Order ##{other.number} into ##{order.number}")
      end
    end

    def set_customer(customer)
      change do
        if order.customer_voucher && order.customer_voucher.customer != customer
          raise Error, "The voucher belongs to #{order.customer.name}. Remove it before you change the member."
        end

        order.update!(customer: customer)
      end
    end

    def apply_discount(type:, value:, reason:)
      require_manager!
      change do
        order.update!(
          discount_type: type.presence || raise(Error, "Choose a discount type."),
          discount_value: Money.parse(value, "Discount"),
          discount_reason: require_reason!(reason),
          discount_line: nil,
          customer_voucher: nil
        )
        log_discount(:discount, reason: reason)
      end
    end

    # line_id is the dish a free item voucher pays for.
    def apply_voucher(code, line_id: nil)
      result = ::Vouchers::RedemptionService.new(restaurant_id: order.restaurant.public_id).verify(identifier: code)
      raise Error, result[:message] unless result[:success]

      customer_voucher = CustomerVoucher.find_by!(public_id: result[:data][:public_id])
      voucher = customer_voucher.voucher
      raise Error, "This voucher is not valid today." unless within_validity?(voucher)

      change do
        protect_manual_discount!
        if PosOrder.open.where(customer_voucher: customer_voucher).where.not(id: order.id).exists?
          raise Error, "This voucher is already used on another open order."
        end

        order.update!(
          customer_voucher: customer_voucher,
          customer: customer_voucher.customer,
          discount_type: voucher.free_items? ? :free_item : voucher.voucher_type,
          discount_value: voucher.free_items? ? nil : voucher.value,
          discount_line: voucher.free_items? ? free_line!(line_id) : nil,
          discount_reason: "Voucher #{voucher.name}"
        )
        log_discount(:voucher, reason: order.discount_reason)
      end
    end

    def remove_discount
      change do
        protect_manual_discount!
        log_discount(:remove_discount, reason: order.discount_reason) if order.discount_type
        order.update!(discount_type: nil, discount_value: nil, discount_reason: nil, discount_line: nil, customer_voucher: nil)
      end
    end

    def void(reason: nil, restock: false)
      order.with_lock do
        require_open!
        raise Error, "Refund the payments before you void this order." if order.net_paid.positive?

        if order.pos_order_lines.any? { |line| !line.draft? }
          require_manager!
          require_reason!(reason)
        end

        # An empty order that someone opened by mistake is not worth a row.
        log(:void_order, detail: "Order ##{order.number}", amount: order.total, reason: reason) if order.pos_order_lines.any?
        order.pos_order_lines.reject(&:voided?).each do |line|
          line.update!(status: :voided, void_alert: line.sent? || line.ready?)
          StockService.return_line(line, user: user) if restock
        end
        order.pos_order_lines.reset
        order.recalculate
        order.update!(status: :voided, void_reason: reason.presence, closed_at: Time.current)
      end
    end

    def pay(payment_method:, amount:, idempotency_key:, tendered: nil, reference: nil, tip: nil, register_id: nil,
            shift: nil, cash_rounding: nil)
      # Only names: Rails would also take the number of a method, and 4 is a payment through the gateway.
      raise Error, "Choose how the customer pays." unless PosPayment.payment_methods.key?(payment_method)

      once(idempotency_key) do
        require_open!
        raise Error, "Add items before you take payment." if order.pos_order_lines.all?(&:voided?)

        shift ||= open_shift!(register_id)
        # Money that came through the gateway must be written down or refused, never forgotten.
        next settle if order.balance.zero? && payment_method != "online"

        amount = Money.parse(amount, "Payment")
        raise Error, "Payment must be more than zero." if amount.zero?
        raise Error, "Payment is more than the balance of #{format("%.2f", order.balance)}." if amount > order.balance

        tip = tip.present? ? Money.parse(tip, "Tip") : BigDecimal("0")
        rounding = rounding_for(payment_method, amount + tip, cash_rounding)
        due = amount + tip + rounding
        if payment_method == "cash"
          tendered = tendered.present? ? Money.parse(tendered, "Cash received") : due
          raise Error, "Cash received is less than #{format("%.2f", due)}." if tendered < due
        else
          tendered = nil
        end

        order.pos_payments.create!(
          pos_shift: shift, user: user, payment_method: payment_method, amount: amount, rounding: rounding,
          tip: tip, tendered: tendered, reference: reference.presence, idempotency_key: idempotency_key
        )
        order.pos_payments.reset
        settle if order.balance.zero?
      end
    end

    # A refund goes back the way it was paid, and never above what that payment still holds.
    # Tips are not part of the bill, so they are not refunded.
    def refund(payment_id:, amount:, reason:, idempotency_key:, register_id: nil)
      require_manager!
      original = order.pos_payments.payments.find(payment_id)
      unless original.online?
        return record_refund(payment_id: payment_id, amount: amount, reason: reason, idempotency_key: idempotency_key, register_id: register_id)
      end

      OnlineRefundService.new(order.restaurant).refund(
        original, amount: amount, reason: reason, user: user, idempotency_key: idempotency_key, register_id: register_id
      )
      order.reload
    end

    # Writes down money that went back. For the gateway, only Pos::OnlineRefundService calls this.
    def record_refund(payment_id:, amount:, reason:, idempotency_key:, register_id: nil, reference: nil)
      require_manager!

      once(idempotency_key) do
        original = order.pos_payments.payments.find(payment_id)
        amount = Money.parse(amount, "Refund")
        self.class.check_refund!(original, amount)

        order.pos_payments.create!(
          pos_shift: open_shift!(register_id), user: user, refund_of: original, payment_method: original.payment_method,
          amount: amount, rounding: refund_rounding(original, amount), reference: reference,
          reason: require_reason!(reason), idempotency_key: idempotency_key
        )
        log(:refund, detail: original.payment_method.humanize, amount: amount, reason: reason)
        order.pos_payments.reset
        return_points if order.points_earned.positive?
        return_voucher if order.voucher_redemption && fully_refunded?
        order.touch
      end
    end

    # The gateway could not return the money, so staff did it another way. The bill, the reports and the drawer must say how.
    def repay(refund_key, payment_method:, register_id: nil)
      require_manager!
      raise Error, "Choose how the customer got the money." unless PosPayment.payment_methods.key?(payment_method)
      return if payment_method == "online"

      order.with_lock do
        refund = order.pos_payments.refunds.find_by!(idempotency_key: refund_key)
        refund.update!(
          payment_method: payment_method, pos_shift: open_shift!(register_id), user: user, created_at: Time.current,
          rounding: payment_method == "cash" ? repay_rounding(refund) : 0
        )
        order.pos_payments.reset
        order.touch
      end
    end

    private

    # Enough for every tap that can still be on its way.
    KEPT_KEYS = 200
    private_constant :KEPT_KEYS

    attr_reader :order, :user

    # Call it inside change, which locks the order and saves the key together with the dish.
    def repeated?(key)
      return false if key.blank?
      return true if order.applied_keys.include?(key)

      order.applied_keys = (order.applied_keys + [ key.to_s.first(64) ]).last(KEPT_KEYS)
      false
    end

    def change
      order.with_lock do
        require_open!
        result = yield
        order.pos_order_lines.reset
        order.recalculate
        raise Error, "The bill cannot go below the amount already paid. Refund first." if order.balance.negative?

        order.save!
        settle if order.net_paid.positive? && order.balance.zero?
        result
      end
    end

    def log(action, detail:, amount: 0, reason: nil)
      order.restaurant.pos_audit_logs.create!(
        pos_order: order, user: user, action: action, detail: detail, amount: amount, reason: reason.presence
      )
    end

    # The amount is what the discount is worth on the bill as it is now.
    def log_discount(action, reason:)
      order.pos_order_lines.reset
      order.recalculate
      value = order.discount_value
      detail = if order.discount_percentage? then "#{value.to_s("F").delete_suffix(".0")}%"
      elsif order.discount_fixed? then "RM #{format("%.2f", value)}"
      else "Free item"
      end
      log(action, detail: detail, amount: order.discount_amount, reason: reason)
    end

    # Dishes added after the discount was approved change what it is worth.
    def log_final_discount
      return unless user && order.discount_type

      approved = order.restaurant.pos_audit_logs.where(pos_order: order, action: [ :discount, :voucher ]).order(:id).last
      log_discount(:final_discount, reason: order.discount_reason) if approved && approved.amount != order.discount_amount
    end

    def describe(line)
      "#{line.quantity} x #{line.name}"
    end

    # A retried request with the same key changes nothing.
    def once(idempotency_key)
      raise Error, "idempotency_key is required." if idempotency_key.blank?

      order.with_lock do
        yield unless order.pos_payments.exists?(idempotency_key: idempotency_key)
      end
    end

    # Paying first also sends the food to the kitchen, so counter orders need no extra step.
    def settle
      fire_lines(order.pos_order_lines.draft)
      log_final_discount
      order.customer_voucher ? redeem_voucher : earn_points
      order.update!(status: :paid, closed_at: Time.current)
      order.pos_order_lines.reset
    end

    def fire_lines(lines)
      now = Time.current
      lines.includes(pos_item: :pos_recipe_lines).each do |line|
        StockService.consume(line, user: user)
        line.update!(status: :sent, sent_at: now)
      end.size
    end

    def free_line!(line_id)
      order.pos_order_lines.where.not(status: :voided).find_by(id: line_id) ||
        raise(Error, "This voucher gives a free item. Choose the dish that is free.")
    end

    def redeem_voucher
      if order.discount_free_item? && order.free_line.nil?
        raise Error, "The free dish is no longer on the bill. Remove the voucher or apply it to another dish."
      end

      order.customer_voucher.lock!
      result = ::Vouchers::RedemptionService.new(restaurant_id: order.restaurant.public_id).redeem(
        identifier: order.customer_voucher.public_id,
        redeemer_id: user&.id,
        original_amount: order.subtotal,
        final_amount: order.subtotal - order.discount_amount,
        discounted_amount: order.discount_amount
      )
      raise Error, "#{result[:message]} Remove the voucher to continue." unless result[:success]

      order.voucher_redemption = order.customer_voucher.redemptions.order(:id).last
      order.points_earned = [ order.voucher_redemption.final_transaction_amount.to_i, 0 ].max
    end

    # The same rate as a voucher sale: one point per ringgit, before service charge and tax.
    def earn_points
      points = (order.subtotal - order.discount_amount).to_i
      return if order.customer.nil? || points.zero?

      result = ::Customers::LoyaltyPointsService.new(customer: order.customer).earn_points_once(
        points: points, event: "pos_order_paid", source: order, note: "Order ##{order.number}"
      )
      raise Error, result[:message] unless result[:success]

      order.points_earned = points
    end

    def fully_refunded?
      order.refunded_amount >= order.paid_amount
    end

    # Takes back the loyalty points in step with the refund.
    def return_points
      earned = order.points_earned
      owed = (fully_refunded? ? earned : (earned * order.refunded_amount / order.paid_amount).floor) - order.points_returned
      # The customer may have spent them already.
      taken = [ owed, order.customer&.customer_loyalty_point&.current_points.to_i ].min

      if taken.positive?
        ::Customers::LoyaltyPointsService.new(customer: order.customer).adjust_points(
          points_delta: -taken, source: order, note: "Refund of order ##{order.number}"
        )
      end
      order.update!(points_returned: order.points_returned + [ owed, 0 ].max)
    end

    def return_voucher
      redemption = order.voucher_redemption
      order.update!(voucher_redemption: nil)
      redemption.destroy!
    end

    def move_line(selection, target)
      line = order.pos_order_lines.find(selection["id"])
      quantity = (selection["quantity"] || line.quantity).to_i
      raise Error, "#{line.name} is voided." if line.voided?
      raise Error, "Choose between 1 and #{line.quantity} of #{line.name}." unless quantity.between?(1, line.quantity)

      if quantity == line.quantity
        line.update!(pos_order: target)
      else
        line.update!(quantity: line.quantity - quantity)
        line.dup.update!(pos_order: target, quantity: quantity)
      end
    end

    def open_shift!(register_id)
      shifts = order.restaurant.pos_shifts.open.lock
      shifts = shifts.where(pos_register_id: register_id) if register_id.present?
      shifts = shifts.to_a
      raise Error, "Open a shift before you take or return money." if shifts.empty?
      raise Error, "Choose which till takes the money." if shifts.many?

      shifts.first
    end

    # enabled is what the till did, for a sale made without internet.
    def rounding_for(payment_method, amount, enabled = nil)
      enabled = self.class.config_for(order.restaurant).cash_rounding if enabled.nil?
      return BigDecimal("0") unless payment_method == "cash" && enabled

      Money.round_cash(amount) - amount
    end

    # Rounds everything refunded so far, not each part. In the end exactly the cash that came in goes out, without the tip,
    # also when the rounding setting changed since.
    def refund_rounding(original, amount)
      return BigDecimal("0") unless original.cash?

      taken = original.amount + original.rounding
      in_coins = Money.round_cash(taken + original.tip) == taken + original.tip
      rounds = in_coins && (!original.rounding.zero? || self.class.config_for(order.restaurant).cash_rounding)
      taken = Money.round_cash(taken) if rounds

      before = order.pos_payments.where(refund_of_id: original.id)
      together = before.sum(:amount) + amount
      target = if together >= original.amount then taken
      else [ rounds ? Money.round_cash(together) : together, taken ].min
      end
      returned = before.sum("amount + rounding")
      # Never below zero: an earlier part may have been rounded up under another setting.
      [ target, returned ].max - returned - amount
    end

    # The same for parts of an online payment that staff pay back in cash.
    def repay_rounding(refund)
      before = order.pos_payments.cash.where(refund_of_id: refund.refund_of_id).where.not(id: refund.id)
      together = before.sum(:amount) + refund.amount
      returned = before.sum("amount + rounding")
      [ together + rounding_for("cash", together), returned ].max - returned - refund.amount
    end

    def within_validity?(voucher)
      now = Time.current
      (voucher.valid_from.nil? || voucher.valid_from <= now) && (voucher.valid_until.nil? || voucher.valid_until >= now)
    end

    def require_open!
      raise Error, "This order is already #{order.status}." unless order.open?
    end

    def require_manager!
      raise Pundit::NotAuthorizedError unless @manager
    end

    # What a manager approved, only a manager takes away.
    def protect_manual_discount!
      return if order.discount_type.nil? || order.customer_voucher || @manager

      raise Error, "A manager gave this discount. Ask a manager to change it."
    end

    def require_reason!(reason)
      reason.presence || raise(Error, "Give a reason.")
    end
  end
end
