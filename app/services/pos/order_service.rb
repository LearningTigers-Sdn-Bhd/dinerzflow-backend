# frozen_string_literal: true

module Pos
  # Every change to an order goes through here: it locks the order row, applies the change and recalculates the bill.
  class OrderService
    def self.create(restaurant:, user:, order_type:, table: nil, guests: nil, note: nil)
      config = config_for(restaurant)

      restaurant.transaction do
        # Serialises order numbering per restaurant.
        Restaurant.lock("FOR NO KEY UPDATE").find(restaurant.id)
        restaurant.pos_orders.create!(
          opened_by: user,
          number: restaurant.pos_orders.maximum(:number).to_i + 1,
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

    def initialize(order, user:, manager: false)
      @order = order
      @user = user
      @manager = manager
    end

    def update(attributes)
      change { order.update!(attributes) }
    end

    def add_line(item:, quantity: 1, modifiers: [], note: nil, guest_batch: nil)
      raise Error, "#{item.name} is sold out." unless item.is_available

      quantity = quantity.to_i
      raise Error, "Quantity must be at least 1." unless quantity.positive?

      chosen = item.resolve_modifiers(modifiers)
      attributes = {
        pos_item_id: item.id,
        name: item.name,
        unit_price: item.price + chosen.sum(BigDecimal("0")) { |modifier| BigDecimal(modifier["price"].to_s) },
        modifiers: chosen,
        note: note.presence,
        guest_batch: guest_batch
      }

      change do
        same = order.pos_order_lines.draft.detect { |line| attributes.all? { |key, value| line[key] == value } }
        if same
          same.update!(quantity: same.quantity + quantity)
        else
          order.pos_order_lines.create!(attributes.merge(quantity: quantity))
        end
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
          line.update!(status: :voided, void_reason: require_reason!(reason))
          StockService.return_line(line, user: user) if restock
        end
      end
    end

    # With guest_batch, sends only what that diner ordered and not what staff are still typing.
    def fire(guest_batch: nil)
      change do
        drafts = order.pos_order_lines.draft
        drafts = drafts.where(guest_batch: guest_batch) if guest_batch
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
      end
    end

    def remove_discount
      change do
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

        order.pos_order_lines.reject(&:voided?).each do |line|
          line.update!(status: :voided)
          StockService.return_line(line, user: user) if restock
        end
        order.pos_order_lines.reset
        order.recalculate
        order.update!(status: :voided, void_reason: reason.presence, closed_at: Time.current)
      end
    end

    def pay(payment_method:, amount:, idempotency_key:, tendered: nil, reference: nil, tip: nil, register_id: nil)
      once(idempotency_key) do
        require_open!
        raise Error, "Add items before you take payment." if order.pos_order_lines.all?(&:voided?)

        shift = open_shift!(register_id)
        next settle if order.balance.zero?

        amount = Money.parse(amount, "Payment")
        raise Error, "Payment must be more than zero." if amount.zero?
        raise Error, "Payment is more than the balance of #{format("%.2f", order.balance)}." if amount > order.balance

        tip = tip.present? ? Money.parse(tip, "Tip") : BigDecimal("0")
        rounding = rounding_for(payment_method, amount + tip)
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

      once(idempotency_key) do
        original = order.pos_payments.payments.find(payment_id)
        amount = Money.parse(amount, "Refund")
        refundable = original.amount - order.pos_payments.where(refund_of_id: original.id).sum(:amount)
        raise Error, "Refund must be more than zero." if amount.zero?
        raise Error, "Only #{format("%.2f", refundable)} is left to refund on this payment." if amount > refundable

        order.pos_payments.create!(
          pos_shift: open_shift!(register_id), user: user, refund_of: original, payment_method: original.payment_method,
          amount: amount, rounding: rounding_for(original.payment_method, amount),
          reason: require_reason!(reason), idempotency_key: idempotency_key
        )
        order.pos_payments.reset
        return_voucher if order.voucher_redemption
        order.touch
      end
    end

    private

    attr_reader :order, :user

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
      redeem_voucher if order.customer_voucher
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
    end

    # Takes back the loyalty points in step with the refund. A full refund also gives the voucher back.
    def return_voucher
      redemption = order.voucher_redemption
      refunded = order.refunded_amount
      full = refunded >= order.paid_amount
      earned = redemption.final_transaction_amount.to_i
      owed = (full ? earned : (earned * refunded / order.paid_amount).floor) - order.points_returned
      # The customer may have spent them already.
      taken = [ owed, order.customer&.customer_loyalty_point&.current_points.to_i ].min

      if taken.positive?
        ::Customers::LoyaltyPointsService.new(customer: order.customer).adjust_points(
          points_delta: -taken, source: order, note: "Refund of order ##{order.number}"
        )
      end
      order.update!(points_returned: order.points_returned + [ owed, 0 ].max)
      return unless full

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

    def rounding_for(payment_method, amount)
      return BigDecimal("0") unless payment_method == "cash" && self.class.config_for(order.restaurant).cash_rounding

      Money.round_cash(amount) - amount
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

    def require_reason!(reason)
      reason.presence || raise(Error, "Give a reason.")
    end
  end
end
