# frozen_string_literal: true

module Pos
  module Einvoicing
    class Service
      BUYER_FIELDS = %w[name tin id_type id_value sst_number email phone address city postcode state_code country_code].freeze
      # LHDN needs a moment before a sent document shows up in a search.
      LOST_AFTER = 15.minutes

      def initialize(restaurant)
        @restaurant = restaurant
      end

      def enabled?
        profile&.enabled? || false
      end

      # An e-invoice in the name of one buyer. It reports what the restaurant kept: the bill less any refund.
      def issue(order, buyer)
        require_enabled!
        buyer = checked_buyer(buyer)
        einvoice = order.with_lock do
          raise Error, "Only a paid bill can have an e-invoice." unless order.paid?
          raise Error, "This bill is already on an e-invoice." if order.pos_einvoice
          raise Error, "This bill was refunded in full." unless order.net_paid.positive?

          create(:individual, [ [ order, order.net_paid ] ], buyer: buyer, order: order, prefix: "POS")
        end
        SubmitEinvoiceJob.perform_later(einvoice.id)
        einvoice
      end

      # LHDN wants the monthly summary of all other sales within 7 days after the month ends.
      def consolidate(month)
        require_enabled!
        raise Error, "The month is not over yet." if month.end_of_month >= Time.current.in_time_zone(@restaurant.timezone).to_date

        einvoices = profile.with_lock do
          unreported(month).includes(:pos_payments).where(total: ..CONSOLIDATION_LIMIT).order(:id)
            .select { |order| order.net_paid.positive? }
            .each_slice(LINES_PER_DOCUMENT).map do |orders|
              create(:consolidated, orders.map { |order| [ order, order.net_paid ] }, buyer: GENERAL_PUBLIC, period: month.beginning_of_month, prefix: "CONS")
            end
        end
        einvoices.each { |einvoice| SubmitEinvoiceJob.perform_later(einvoice.id) }
      end

      # Paid bills of the month that no e-invoice reports yet.
      def unreported(month)
        zone = ActiveSupport::TimeZone[@restaurant.timezone]
        first = zone.local(month.year, month.month)
        @restaurant.pos_orders.paid.where(pos_einvoice_id: nil, closed_at: first...first.next_month)
      end

      # Money returned after LHDN already has the sale needs a refund note.
      def issue_refund_notes
        return unless enabled?

        PosPayment.refunds.where(pos_einvoice_id: nil).joins(pos_order: :pos_einvoice)
          .where(pos_orders: { restaurant_id: @restaurant.id }, pos_einvoices: { status: :valid }).find_each do |refund|
          einvoice = refund.with_lock do
            next if refund.pos_einvoice_id

            order = refund.pos_order
            original = order.pos_einvoice
            create(:refund_note, [ [ order, refund.amount ] ], buyer: original.buyer, order: order, original: original, prefix: "RN").tap do |note|
              refund.update!(pos_einvoice: note)
            end
          end
          SubmitEinvoiceJob.perform_later(einvoice.id) if einvoice
        end
      end

      def send_to_lhdn(einvoice)
        return unless enabled?
        # Only one worker gets to send it.
        return if PosEinvoice.where(id: einvoice.id, status: :pending, submitted_at: nil).update_all(submitted_at: Time.current).zero?

        einvoice.reload
        answer = client.submit(einvoice.internal_id, Document.new(einvoice).as_json)
        accepted = Array(answer["acceptedDocuments"]).first
        rejected = Array(answer["rejectedDocuments"]).first
        if accepted
          einvoice.update!(status: :submitted, submission_uid: answer["submissionUid"], uuid: accepted["uuid"], error: nil)
        elsif rejected
          reject(einvoice, Client.describe(rejected["error"]))
        else
          einvoice.update!(error: "LHDN did not confirm the document. Checking again.")
        end
      rescue Client::NotSent => e
        einvoice.update!(submitted_at: nil, error: e.message)
      rescue Client::Refused => e
        reject(einvoice, e.message)
      rescue Client::Unknown => e
        einvoice.update!(error: e.message)
      end

      def refresh(einvoice)
        return unless enabled?
        return find_lost(einvoice) if einvoice.status_pending?

        details = client.details(einvoice.uuid)
        case details["status"].to_s.downcase
        when "valid"
          einvoice.update!(status: :valid, long_id: details["longId"], validated_at: details["dateTimeValidated"] || Time.current, error: nil)
        when "invalid"
          steps = Array(details.dig("validationResults", "validationSteps")).select { |step| step["status"].to_s.casecmp?("invalid") }
          reject(einvoice, steps.filter_map { |step| Client.describe(step["error"]) }.uniq.join(" "))
        when "cancelled"
          release(einvoice, :cancelled)
        end
      rescue Client::NotSent, Client::Refused, Client::Unknown => e
        einvoice.update!(error: e.message)
      end

      def cancel(einvoice, reason)
        require_enabled!
        raise Error, "Give a reason. LHDN keeps it with the e-invoice." if reason.blank?

        einvoice.with_lock do
          raise Error, "Only an accepted e-invoice can be cancelled, within 72 hours and before a refund note." unless einvoice.cancellable?

          client.cancel(einvoice.uuid, reason)
          einvoice.cancel_reason = reason
          release(einvoice, :cancelled)
        end
      rescue Client::NotSent, Client::Refused, Client::Unknown => e
        raise Error, "LHDN did not cancel it: #{e.message}"
      end

      # For a monthly summary or refund note that LHDN rejected. A rejected single e-invoice is issued again with the right buyer.
      def resend(einvoice)
        require_enabled!
        einvoice.with_lock do
          raise Error, "Only a rejected e-invoice can be sent again." unless einvoice.status_invalid? && !einvoice.individual?

          einvoice.update!(status: :pending, submitted_at: nil, uuid: nil, error: nil, internal_id: next_id(einvoice.internal_id.split("-").first))
        end
        SubmitEinvoiceJob.perform_later(einvoice.id)
      end

      private

      def profile
        @restaurant.pos_einvoice_profile
      end

      def client
        @client ||= Client.new(profile)
      end

      def require_enabled!
        raise Error, "E-invoicing is not switched on for this restaurant." unless enabled?
      end

      def create(kind, sales, buyer:, prefix:, order: nil, original: nil, period: nil)
        einvoice = @restaurant.pos_einvoices.create!(
          kind: kind, buyer: buyer, pos_order: order, original: original, period: period, internal_id: next_id(prefix),
          amount: sales.sum { |_, amount| amount },
          lines: sales.map { |sale, amount| Document.line_for(sale, amount, "Food and beverage, receipt #{sale.number}") }
        )
        return einvoice if kind == :refund_note

        # The amount is already net of these refunds, so they need no note later.
        ids = sales.map { |sale, _| sale.id }
        PosOrder.where(id: ids).update_all(pos_einvoice_id: einvoice.id)
        PosPayment.refunds.where(pos_order_id: ids, pos_einvoice_id: nil).update_all(pos_einvoice_id: einvoice.id)
        einvoice
      end

      def next_id(prefix)
        "#{prefix}-#{@restaurant.id}-#{SecureRandom.alphanumeric(12).upcase}"
      end

      def reject(einvoice, message)
        einvoice.error = message.presence || "LHDN rejected this document without a reason."
        # The buyer may correct the details, so the bill is free again.
        einvoice.individual? ? release(einvoice, :invalid) : einvoice.update!(status: :invalid)
      end

      def release(einvoice, status)
        einvoice.transaction do
          einvoice.update!(status: status)
          next if einvoice.refund_note?

          einvoice.covered_orders.update_all(pos_einvoice_id: nil)
          einvoice.covered_refunds.update_all(pos_einvoice_id: nil)
        end
      end

      def find_lost(einvoice)
        return if einvoice.submitted_at.nil?

        found = client.find_sent(einvoice.internal_id, einvoice.submitted_at)
        if found
          einvoice.update!(status: :submitted, uuid: found["uuid"], submission_uid: found["submissionUID"] || found["submissionUid"], error: nil)
        elsif einvoice.submitted_at < LOST_AFTER.ago
          # LHDN never got it, so the next run sends it again.
          einvoice.update!(submitted_at: nil)
        end
      end

      def checked_buyer(input)
        buyer = BUYER_FIELDS.index_with { |field| input[field].to_s.strip }
        buyer["tin"] = buyer["tin"].upcase.delete(" ")
        buyer["id_value"] = buyer["id_value"].gsub(/[^A-Za-z0-9]/, "")
        buyer["phone"] = Einvoicing.phone(buyer["phone"])
        buyer["country_code"] = buyer["country_code"].presence || "MYS"

        problem =
          if (BUYER_FIELDS - %w[sst_number]).any? { |field| buyer[field].blank? } then "Fill in all buyer details."
          elsif buyer.values.any? { |value| value.length > 300 } then "The buyer details are too long."
          elsif !buyer["tin"].match?(/\A[A-Z]{1,2}\d{8,12}\z/) then "Enter the tax number (TIN) as letters then digits, such as IG12345678901."
          elsif !ID_TYPES.include?(buyer["id_type"]) then "Choose an ID type."
          elsif !buyer["email"].match?(URI::MailTo::EMAIL_REGEXP) then "Enter a valid email."
          elsif !buyer["phone"].match?(PHONE) then "Enter a valid phone number."
          elsif !buyer["postcode"].match?(/\A[A-Za-z0-9 -]{3,10}\z/) then "Enter a valid postcode."
          elsif !STATE_CODES.include?(buyer["state_code"]) then "Choose a state."
          elsif !buyer["country_code"].match?(/\A[A-Z]{3}\z/) then "Choose a country."
          end
        raise Error, problem if problem

        buyer
      end
    end
  end
end
