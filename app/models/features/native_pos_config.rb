# frozen_string_literal: true

module Features
  class NativePosConfig
    include ActiveModel::Validations

    attr_reader :service_charge_rate, :tax_rate, :cash_rounding, :qr_ordering, :qr_auto_accept, :qr_pay_first

    validates :service_charge_rate, :tax_rate, numericality: { in: 0..100 }
    validates :cash_rounding, :qr_ordering, :qr_auto_accept, :qr_pay_first, inclusion: { in: [ true, false ] }

    def initialize(config)
      config = (config || {}).with_indifferent_access
      @service_charge_rate = config.fetch(:service_charge_rate, 0)
      @tax_rate = config.fetch(:tax_rate, 0)
      @cash_rounding = config.fetch(:cash_rounding, true)
      @qr_ordering = config.fetch(:qr_ordering, false)
      @qr_auto_accept = config.fetch(:qr_auto_accept, false)
      @qr_pay_first = config.fetch(:qr_pay_first, false)
    end
  end
end
