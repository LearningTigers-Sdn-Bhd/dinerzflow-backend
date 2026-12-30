# frozen_string_literal: true

module Pos
  # LHDN MyInvois e-invoices for POS sales. Spec: https://sdk.myinvois.hasil.gov.my
  module Einvoicing
    # LHDN state codes. 17 is "not applicable", for buyers abroad.
    STATE_CODES = ("01".."17").to_a.freeze
    PHONE = /\A\+?\d{8,15}\z/
    ID_TYPES = %w[NRIC BRN PASSPORT ARMY].freeze
    # A sale above this may not go in the monthly summary.
    CONSOLIDATION_LIMIT = 10_000
    LINES_PER_DOCUMENT = 100

    GENERAL_PUBLIC = {
      "name" => "General Public", "tin" => "EI00000000010", "id_type" => "BRN", "id_value" => "NA",
      "email" => "NA", "phone" => "NA", "address" => "NA", "city" => "NA", "postcode" => "00000",
      "state_code" => "17", "country_code" => "MYS"
    }.freeze

    def self.phone(value)
      digits = value.to_s.gsub(/\D/, "")
      digits = "6#{digits}" if digits.start_with?("0")
      "+#{digits}"
    end
  end
end
