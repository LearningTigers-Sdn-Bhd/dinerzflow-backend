# frozen_string_literal: true

module Pos
  # Gives money back through the gateway. The bill shows the refund once the gateway accepted it.
  class OnlineRefundService
    # Before this, the first request may still be on its way.
    ASK_AGAIN_AFTER = 5.minutes
    FAILED = "Curlec could not deliver this refund."
    UNKNOWN = "Curlec did not answer, so this refund may have gone through. DinerzFlow keeps asking Curlec, and the bill shows " \
              "the refund once it is sure. Do not pay it back another way."

    def initialize(restaurant)
      @restaurant = restaurant
    end

    def refund(payment, amount:, reason:, user:, idempotency_key:, register_id: nil)
      raise Error, "idempotency_key is required." if idempotency_key.blank?

      is_new = false
      attempt = payment.pos_order.with_lock do
        tries = @restaurant.pos_online_refunds.where(pos_payment: payment)
        done = tries.where(idempotency_key: idempotency_key).where.not(status: :refused).last
        next done if done

        amount = Money.parse(amount, "Refund")
        unknown = tries.underway.last
        # The same request again is safe, because the gateway knows its key.
        next unknown if unknown && unknown.amount == amount
        raise Error, "An earlier refund of this payment is still being checked with Curlec. Try again in a few minutes." if unknown

        OrderService.check_refund!(payment, amount)
        raise Error, "Give a reason." if reason.blank?
        raise Error, "Open a shift before you take or return money." unless @restaurant.pos_shifts.open.exists?

        is_new = true
        tries.create!(
          pos_order: payment.pos_order, user: user, amount: amount, reason: reason, idempotency_key: idempotency_key,
          pos_register: @restaurant.pos_registers.find_by(id: register_id)
        )
      end
      if attempt.sent?
        raise Error, "Curlec did not confirm this refund for an hour. Solve it in POS setup, under Payments." unless attempt.may_ask?

        ask(attempt, is_new)
      end
      record(attempt) if attempt.accepted?
      attempt
    end

    # Finds out what became of a refund. Safe to call at any time.
    def check(attempt)
      look_up(attempt) if attempt.sent?
      record(attempt) if attempt.accepted?
      finish(attempt, client.refund_status(attempt.gateway_refund_id)) if attempt.recorded?
    end

    # Staff looked in the Curlec dashboard, and say how the customer got the money in the end.
    def resolve(attempt, user:, reason:, payment_method:, register_id: nil)
      raise Error, "This refund is already done." unless attempt.needs_staff?

      stop_if_refunded(attempt) if attempt.sent?
      attempt.pos_order.with_lock do
        attempt.lock!
        raise Error, "This refund is already done." unless attempt.needs_staff?

        PosAuditLog.resolve!(attempt, user: user, reason: reason, detail: "Refund #{attempt.gateway_refund_id || attempt.public_id}")
        write_down(attempt) if attempt.sent? || attempt.accepted?
        OrderService.new(attempt.pos_order, user: user, manager: true)
                    .repay(ledger_key(attempt), payment_method: payment_method, register_id: register_id)
        attempt.handled!
      end
    end

    private

    # Two processes may work on one refund. A late answer must not undo what the other one wrote.
    def move(attempt, from, **changes)
      attempt.with_lock { attempt.update!(changes) if from.include?(attempt.status) }
    end

    def ask(attempt, is_new)
      answer = submit(attempt, is_new)
      if answer["status"] == "failed"
        move(attempt, %w[sent], status: :refused, gateway_refund_id: answer["id"], error: "Curlec could not refund this payment.")
        raise Error, "Curlec could not refund this payment."
      end

      accept(attempt, answer)
    rescue GatewayClient::Unreachable
      raise Error, UNKNOWN
    end

    def submit(attempt, is_new)
      request(attempt)
    rescue GatewayClient::Unreachable
      raise
    rescue Error => e
      if is_new
        move(attempt, %w[sent], status: :refused, error: e.message)
        raise
      end

      # A no to the second request says nothing about the first one. So the refund keeps its key until somebody is sure.
      found = find(attempt)
      return found if found

      move(attempt, %w[sent], error: e.message)
      raise Error, "#{e.message} An earlier try may still have worked, so do not pay it back another way. " \
                   "If the bill does not show it in an hour, solve it in POS setup, under Payments."
    end

    # Not seeing the refund proves nothing, and asking again is safe only with the same key.
    def look_up(attempt)
      found = find(attempt)
      return take(attempt, found) if found
      return if attempt.created_at > ASK_AGAIN_AFTER.ago || !attempt.may_ask?

      begin
        take(attempt, request(attempt))
      rescue GatewayClient::Unreachable
        raise
      rescue Error => e
        move(attempt, %w[sent], error: e.message)
      end
    end

    # A manager promised this money. So a refund that failed also goes on the bill, and then to the list for staff.
    def take(attempt, answer)
      accept(attempt, answer)
      return unless answer["status"] == "failed"

      write_down(attempt)
      move(attempt, %w[accepted], status: :bounced, error: FAILED)
    end

    # The last look before staff pay it another way.
    def stop_if_refunded(attempt)
      found = begin
        find(attempt)
      rescue Error
        # Curlec cannot be asked, for example with old keys. Then the word of the staff counts.
        nil
      end
      return if found.nil? || found["status"] == "failed"

      accept(attempt, found)
      record(attempt)
      raise Error, "Curlec has this refund, and it is on the bill now. Do not pay it again."
    end

    def request(attempt)
      client.refund(attempt.pos_payment.reference, sen: (attempt.amount * 100).to_i, key: attempt.public_id)
    end

    def find(attempt)
      client.refunds(attempt.pos_payment.reference).find { |refund| refund["receipt"] == attempt.public_id }
    end

    def accept(attempt, answer)
      move(attempt, %w[sent refused], status: :accepted, gateway_refund_id: answer.fetch("id"), error: nil)
    end

    def record(attempt)
      write_down(attempt)
      move(attempt, %w[accepted], status: :recorded)
    end

    # Once per refund, however often it is called.
    def write_down(attempt)
      shifts = @restaurant.pos_shifts.open
      shift = shifts.find_by(pos_register_id: attempt.pos_register_id) || shifts.order(:id).first
      raise Error, "This refund is not on the bill yet. Open a shift, and the bill will show it in a few minutes." unless shift

      OrderService.new(attempt.pos_order, user: attempt.user, manager: true).record_refund(
        payment_id: attempt.pos_payment_id, amount: attempt.amount, reason: attempt.reason, reference: attempt.gateway_refund_id,
        idempotency_key: ledger_key(attempt), register_id: shift.pos_register_id
      )
    end

    def ledger_key(attempt)
      "refund-#{attempt.public_id}"
    end

    def finish(attempt, answer)
      case answer["status"]
      when "processed" then move(attempt, %w[recorded], status: :processed)
      when "failed" then move(attempt, %w[recorded], status: :bounced, error: FAILED)
      else attempt.touch
      end
    end

    def client
      @client ||= GatewayClient.new(@restaurant.pos_payment_profile || raise(Error, "Online payment is not set up."))
    end
  end
end
