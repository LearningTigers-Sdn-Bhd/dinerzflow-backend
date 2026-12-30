# frozen_string_literal: true

module Pos
  module Einvoicing
    # Builds the UBL 2.1 JSON of one e-invoice. Version 1.0 documents carry no digital signature.
    # shortcut: MYR and unsigned v1.0 only, add v1.1 signing when LHDN retires 1.0.
    class Document
      VERSION = "1.0"
      TYPE_CODES = { "individual" => "01", "consolidated" => "01", "refund_note" => "04" }.freeze
      CONSOLIDATED_CLASS = "004"
      OTHERS_CLASS = "022"

      # Splits part of a bill into what was taxed, what was not (service charge), and the tax.
      def self.line_for(order, amount, description)
        ratio = amount / order.total
        tax = (order.tax_amount * ratio).round(2)
        untaxed = order.tax_amount.zero? ? amount : (order.service_charge_amount * ratio).round(2)
        {
          "description" => description, "taxable" => (amount - tax - untaxed).to_s, "untaxed" => untaxed.to_s,
          "tax" => tax.to_s, "rate" => order.tax_rate.to_s
        }
      end

      def initialize(einvoice)
        @einvoice = einvoice
        @profile = einvoice.restaurant.pos_einvoice_profile
        @lines = einvoice.lines.map do |line|
          line.merge(line.slice("taxable", "untaxed", "tax", "rate").transform_values { |value| BigDecimal(value) })
        end
      end

      def as_json(*)
        {
          "_D" => "urn:oasis:names:specification:ubl:schema:xsd:Invoice-2",
          "_A" => "urn:oasis:names:specification:ubl:schema:xsd:CommonAggregateComponents-2",
          "_B" => "urn:oasis:names:specification:ubl:schema:xsd:CommonBasicComponents-2",
          "Invoice" => [ invoice ]
        }
      end

      private

      attr_reader :einvoice, :profile, :lines

      def invoice
        now = Time.current.utc
        body = {
          "ID" => text(einvoice.internal_id),
          "IssueDate" => text(now.to_date.iso8601),
          "IssueTime" => text(now.strftime("%H:%M:%SZ")),
          "InvoiceTypeCode" => [ { "_" => TYPE_CODES.fetch(einvoice.kind), "listVersionID" => VERSION } ],
          "DocumentCurrencyCode" => text("MYR"),
          "TaxCurrencyCode" => text("MYR")
        }
        if einvoice.consolidated?
          body["InvoicePeriod"] = [ {
            "StartDate" => text(einvoice.period.beginning_of_month.iso8601), "EndDate" => text(einvoice.period.end_of_month.iso8601),
            "Description" => text("Monthly")
          } ]
        end
        if einvoice.original
          body["BillingReference"] = [ {
            "InvoiceDocumentReference" => [ { "ID" => text(einvoice.original.internal_id), "UUID" => text(einvoice.original.uuid) } ]
          } ]
        end
        body.merge(
          "AccountingSupplierParty" => [ { "Party" => [ supplier ] } ],
          "AccountingCustomerParty" => [ { "Party" => [ party(einvoice.buyer) ] } ],
          "InvoiceLine" => lines.each_with_index.map { |line, index| invoice_line(line, index + 1) },
          "TaxTotal" => tax_total(lines, with_rate: false),
          "LegalMonetaryTotal" => [ monetary_total ]
        )
      end

      def supplier
        details = profile.attributes.slice("tin", "sst_number", "email", "phone", "address", "city", "postcode", "state_code")
        {
          "IndustryClassificationCode" => [ { "_" => profile.msic_code, "name" => profile.business_activity } ],
          **party(details.merge("name" => profile.legal_name, "id_type" => "BRN", "id_value" => profile.registration_number))
        }
      end

      def party(details)
        ids = { "TIN" => details["tin"], details["id_type"] => details["id_value"], "SST" => details["sst_number"].presence }.compact
        {
          "PartyIdentification" => ids.map { |scheme, id| { "ID" => [ { "_" => id, "schemeID" => scheme } ] } },
          "PostalAddress" => [ {
            "CityName" => text(details["city"]),
            "PostalZone" => text(details["postcode"]),
            "CountrySubentityCode" => text(details["state_code"]),
            "AddressLine" => [ details["address"], "", "" ].map { |line| { "Line" => text(line) } },
            "Country" => [ { "IdentificationCode" => text(details["country_code"].presence || "MYS") } ]
          } ],
          "PartyLegalEntity" => [ { "RegistrationName" => text(details["name"]) } ],
          "Contact" => [ { "Telephone" => text(details["phone"]), "ElectronicMail" => text(details["email"]) } ]
        }
      end

      def invoice_line(line, number)
        net = line["taxable"] + line["untaxed"]
        summary = einvoice.consolidated? || einvoice.original&.consolidated?
        {
          "ID" => text(number.to_s),
          "InvoicedQuantity" => [ { "_" => 1, "unitCode" => "C62" } ],
          "LineExtensionAmount" => money(net),
          "AllowanceCharge" => [ { "ChargeIndicator" => text(false), "Amount" => money(0) } ],
          "TaxTotal" => tax_total([ line ], with_rate: true),
          "Item" => [ {
            "CommodityClassification" => [ {
              "ItemClassificationCode" => [ { "_" => summary ? CONSOLIDATED_CLASS : OTHERS_CLASS, "listID" => "CLASS" } ]
            } ],
            "Description" => text(line["description"]),
            "OriginCountry" => [ { "IdentificationCode" => text("MYS") } ]
          } ],
          "Price" => [ { "PriceAmount" => money(net) } ],
          "ItemPriceExtension" => [ { "Amount" => money(net) } ]
        }
      end

      def tax_total(rows, with_rate:)
        taxed = rows.select { |row| row["taxable"].positive? }
        untaxed = sum(rows, "untaxed")
        subtotals = []
        if taxed.any?
          rate = with_rate ? rows.first["rate"] : nil
          subtotals << tax_subtotal("02", sum(taxed, "taxable"), sum(taxed, "tax"), rate: rate)
        end
        subtotals << tax_subtotal("E", untaxed, 0, reason: "No tax charged on this part") if untaxed.positive? || taxed.empty?
        [ { "TaxAmount" => money(sum(rows, "tax")), "TaxSubtotal" => subtotals } ]
      end

      def tax_subtotal(code, taxable, tax, rate: nil, reason: "")
        subtotal = { "TaxableAmount" => money(taxable), "TaxAmount" => money(tax) }
        subtotal["Percent"] = [ { "_" => rate.to_f } ] if rate
        subtotal["TaxCategory"] = [ {
          "ID" => text(code), "TaxExemptionReason" => text(reason),
          "TaxScheme" => [ { "ID" => [ { "_" => "OTH", "schemeID" => "UN/ECE 5153", "schemeAgencyID" => "6" } ] } ]
        } ]
        subtotal
      end

      def monetary_total
        net = sum(lines, "taxable") + sum(lines, "untaxed")
        gross = net + sum(lines, "tax")
        {
          "LineExtensionAmount" => money(net), "TaxExclusiveAmount" => money(net), "TaxInclusiveAmount" => money(gross),
          "AllowanceTotalAmount" => money(0), "ChargeTotalAmount" => money(0), "PayableRoundingAmount" => money(0),
          "PayableAmount" => money(gross)
        }
      end

      def sum(rows, key)
        rows.sum(BigDecimal("0")) { |row| row[key] }
      end

      def text(value)
        [ { "_" => value } ]
      end

      # The amounts are exact until here. JSON needs a number.
      def money(amount)
        [ { "_" => amount.to_f, "currencyID" => "MYR" } ]
      end
    end
  end
end
