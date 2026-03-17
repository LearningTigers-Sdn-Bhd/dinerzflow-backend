# frozen_string_literal: true

module Vouchers
  class AnalyticsService
    VALID_PERIODS = [ 7, 14, 21 ].freeze

    def initialize(restaurant, period: 7, start_date: Date.today)
      @restaurant = restaurant
      @vouchers = restaurant.vouchers
      @customer_vouchers = CustomerVoucher.where(voucher_id: @vouchers.pluck(:id))
      @period = VALID_PERIODS.include?(period.to_i) ? period.to_i : 7
      @start_date = start_date.is_a?(Date) ? start_date : Date.parse(start_date.to_s)
    end

    def call
      {
        summary: summary_stats,
        top_vouchers: top_vouchers_stats,
        recent_activity: recent_activity_stats,
        redemption_trends: redemption_trends_stats
      }
    end

    private

    def summary_stats
      {
        total_vouchers: @vouchers.count,
        active_vouchers: @vouchers.active.count,
        total_distributed: @customer_vouchers.count,
        total_redeemed: CustomerVoucherRedemption.where(customer_voucher_id: @customer_vouchers.pluck(:id)).count,
        redemption_rate: calculate_redemption_rate(@customer_vouchers)
      }
    end

    def top_vouchers_stats
      @vouchers.joins(:customer_vouchers)
               .select("vouchers.name, vouchers.code, COUNT(DISTINCT customer_vouchers.id) as distribution_count")
               .group("vouchers.id")
               .order("distribution_count DESC")
               .limit(5)
               .map do |v|
                 redemptions = CustomerVoucherRedemption.where(customer_voucher_id: CustomerVoucher.where(voucher_id: v.id).pluck(:id)).count
                 {
                   name: v.name,
                   code: v.code,
                   distributions: v.distribution_count,
                   redemptions: redemptions,
                   rate: v.distribution_count.positive? ? ((redemptions.to_f / v.distribution_count) * 100).round(2) : 0
                 }
               end
    end

    def recent_activity_stats
      # Combine distributions and redemptions? Or just redemptions?
      # Let's show recent redemptions as primary activity
      CustomerVoucherRedemption.where(customer_voucher_id: @customer_vouchers.pluck(:id))
                               .order(redeemed_at: :desc)
                               .limit(10)
                               .includes(customer_voucher: [ :customer, :voucher ])
                               .map do |r|
                                 {
                                   customer_name: r.customer_voucher.customer.name,
                                   voucher_name: r.customer_voucher.voucher.name,
                                   voucher_code: r.customer_voucher.voucher.code,
                                   action: "redeemed",
                                   timestamp: r.redeemed_at
                                 }
                               end
    end

    def redemption_trends_stats
      range_start = @start_date - (@period - 1).days
      range_end   = @start_date

      # Query DB — sparse (only days with ≥1 redemption)
      counts_by_date = CustomerVoucherRedemption
        .where(customer_voucher_id: @customer_vouchers.pluck(:id))
        .where("DATE(redeemed_at) BETWEEN ? AND ?", range_start, range_end)
        .group("DATE(redeemed_at)")
        .count

      # Zero-fill every day in the window
      (range_start..range_end).map do |date|
        { date: date, count: counts_by_date[date] || 0 }
      end
    end

    def calculate_redemption_rate(scope)
      distributed = scope.count
      return 0 if distributed.zero?

      redeemed_count = CustomerVoucherRedemption.where(customer_voucher_id: scope.pluck(:id))
                                                .select(:customer_voucher_id)
                                                .distinct
                                                .count
      ((redeemed_count.to_f / distributed) * 100).round(2)
    end
  end
end
