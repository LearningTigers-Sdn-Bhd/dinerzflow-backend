# frozen_string_literal: true

module Pos
  class SubmitEinvoiceJob < ApplicationJob
    def perform(einvoice_id)
      einvoice = PosEinvoice.find_by(id: einvoice_id)
      Einvoicing::Service.new(einvoice.restaurant).send_to_lhdn(einvoice) if einvoice
    end
  end
end
