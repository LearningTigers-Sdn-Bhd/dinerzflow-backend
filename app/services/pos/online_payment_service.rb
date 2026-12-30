# frozen_string_literal: true

module Pos
  # Takes money through the gateway. Only the gateway itself can say that a payment arrived.
  class OnlinePaymentService
    # The gateway asks for at least 15 minutes.
    LIFETIME = 20.minutes
    REUSE_UNTIL = 5.minutes
    MINIMUM = BigDecimal("1")
    # Longer than the gateway may take to answer.
    CREATING = 1.minute
    BUSY = "Another payment page for this bill is still open. Try again in a moment."
    MISMATCH = "Curlec reports another amount or currency."

    def initialize(restaurant)
      @restaurant = restaurant
    end

    def enabled?
      profile&.enabled? || false
    end

    # The same open bill and amount gives the same link, so two phones at a table do not pay twice.
    # A bill never has two links that work: the old one is dead before the new one is made.
    def start(order, amount: nil, user: nil, register_id: nil)
      raise Error, "Online payment is off for this restaurant." unless enabled?

      same = order.with_lock do
        waiting(order).where.not(link_id: nil).where(amount: due(order, amount), expires_at: REUSE_UNTIL.from_now..).last
      end
      return same if same

      waiting(order).find_each do |online|
        cancel(online)
        raise Error, BUSY if online.reload.pending?
      end

      online = order.with_lock do
        # Again, because the diner may have paid the old link just now.
        amount = due(order, amount)
        raise Error, BUSY if waiting(order).exists?

        @restaurant.pos_online_payments.create!(
          pos_order: order, amount: amount, user: user, expires_at: LIFETIME.from_now,
          pos_register: @restaurant.pos_registers.find_by(id: register_id)
        )
      end
      create_link(online)
    rescue ActiveRecord::RecordNotUnique
      raise Error, BUSY
    end

    # Asks the gateway, and puts the money on the bill when it is there. Safe to call at any time, any number of times.
    # Also for a link we stopped: if money came in after all, it must not get lost.
    def refresh(online)
      return online if online.link_id.nil? || settled?(online)

      link = client.link(online.link_id)
      case link["status"]
      when "paid" then settle(online, link)
      when "expired", "cancelled" then online.with_lock { online.update!(status: link["status"]) if online.pending? }
      end
      online
    end

    # When the diner paid a moment before, the money is taken instead.
    def cancel(online)
      return online unless online.pending?

      if online.link_id.nil?
        # Another request is asking the gateway for this link right now.
        raise Error, BUSY if online.created_at > CREATING.ago

        online.with_lock { online.cancelled! if online.pending? && online.link_id.nil? }
        return online
      end

      begin
        client.cancel_link(online.link_id)
        online.with_lock { online.cancelled! if online.pending? }
        online
      rescue GatewayClient::Unreachable
        raise
      rescue Error
        refresh(online)
      end
    end

    def cancel_waiting(order)
      waiting(order).find_each do |online|
        cancel(online)
      rescue Error => e
        # It stays pending, so the regular check still finds the money if someone pays.
        Rails.logger.warn("[Pos::OnlinePaymentService] could not cancel #{online.public_id}: #{e.message}")
      end
    end

    # Tries again to put money on the bill, for example after a shift was opened.
    def retry_unapplied(online)
      link = client.link(online.link_id)
      online.with_lock do
        raise Error, "This payment is already #{online.status}." unless online.unapplied?
        payment = captured(online, link)
        raise Error, "#{MISMATCH} Refund it in the Curlec dashboard." unless payment

        # The first answer may have shown another try of the customer. A later refund needs the right one.
        online.assign_attributes(gateway_payment_id: payment["payment_id"], gateway_method: payment["method"])
        apply(online)
      end
      raise Error, online.error if online.unapplied?

      online
    end

    private

    def waiting(order)
      @restaurant.pos_online_payments.pending.where(pos_order: order)
    end

    def settled?(online)
      online.paid? || online.unapplied? || online.handled?
    end

    # What the customer has to pay now, checked under the lock of the order.
    def due(order, amount)
      raise Error, "This order is already #{order.status}." unless order.open?
      raise Error, "Open a shift before you take or return money." unless @restaurant.pos_shifts.open.exists?

      amount = amount.present? ? Money.parse(amount, "Payment") : order.balance
      raise Error, "Payment is more than the balance of #{format("%.2f", order.balance)}." if amount > order.balance
      raise Error, "Online payment starts at RM #{format("%.2f", MINIMUM)}." if amount < MINIMUM

      amount
    end

    # The payment at the gateway, when it is exactly the money we asked for.
    def captured(online, link)
      return unless link["amount_paid"] == (online.amount * 100).to_i && link["currency"] == "MYR"

      Array(link["payments"]).find { |payment| payment["status"] == "captured" && payment["payment_id"].present? }
    end

    def create_link(online)
      link = client.create_link(
        sen: (online.amount * 100).to_i, reference: online.public_id, expires_at: online.expires_at,
        description: "#{@restaurant.name}, order ##{online.pos_order.number}"
      )
      online.update!(link_id: link.fetch("id"), url: link.fetch("short_url"))
      return online if online.reload.pending? && online.pos_order.reload.open?

      # The bill closed while the gateway was busy.
      cancel(online)
      raise Error, "This order is already #{online.pos_order.status}."
    rescue Error => e
      online.update!(status: :cancelled, error: e.message) if online.link_id.nil?
      raise
    end

    def settle(online, link)
      payment = captured(online, link)
      online.with_lock do
        next if settled?(online)

        shown = payment || Array(link["payments"]).first || {}
        online.assign_attributes(gateway_payment_id: shown["payment_id"], gateway_method: shown["method"])
        payment ? apply(online) : online.update!(status: :unapplied, error: MISMATCH)
      end
    end

    def apply(online)
      # Its own savepoint: a bill that refuses the money must not keep half of the payment.
      PosOnlinePayment.transaction(requires_new: true) do
        shifts = @restaurant.pos_shifts.open
        shift = shifts.find_by(pos_register_id: online.pos_register_id) || shifts.order(:id).first
        raise Error, "Open a shift, then try again." unless shift

        OrderService.new(online.pos_order.reload, user: online.user || shift.opened_by).pay(
          payment_method: "online", amount: online.amount, reference: online.gateway_payment_id,
          register_id: shift.pos_register_id, idempotency_key: online.public_id
        )
      end
      online.update!(status: :paid, error: nil)
    rescue Error => e
      online.update!(status: :unapplied, error: e.message)
    end

    def profile
      @restaurant.pos_payment_profile
    end

    def client
      @client ||= begin
        raise Error, "Online payment is not set up." if profile&.key_secret.blank?

        GatewayClient.new(profile)
      end
    end
  end
end
