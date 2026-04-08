# frozen_string_literal: true

module Vouchers
  class AnalyticsService
    VALID_PERIODS = [ 7, 14, 21 ].freeze

    def initialize(restaurant = nil, period: 7, start_date: Time.zone.today, vouchers_scope: nil)
      @restaurant = restaurant
      @vouchers = vouchers_scope || restaurant&.vouchers || Voucher.none
      @customer_vouchers = CustomerVoucher.where(voucher_id: @vouchers.select(:id))
      @period = VALID_PERIODS.include?(period.to_i) ? period.to_i : 7
      @start_date = parse_start_date(start_date)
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
        total_redeemed: CustomerVoucherRedemption.where(customer_voucher_id: @customer_vouchers.select(:id)).count,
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
                  redemptions = CustomerVoucherRedemption.where(customer_voucher_id: CustomerVoucher.where(voucher_id: v.id).select(:id)).count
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
      CustomerVoucherRedemption.where(customer_voucher_id: @customer_vouchers.select(:id))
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

      range_start_utc = Time.zone.local(range_start.year, range_start.month, range_start.day).utc
      range_end_utc = Time.zone.local(range_end.year, range_end.month, range_end.day).end_of_day.utc

      counts_by_date = CustomerVoucherRedemption
        .where(customer_voucher_id: @customer_vouchers.select(:id))
        .where(redeemed_at: range_start_utc..range_end_utc)
        .pluck(:redeemed_at)
        .each_with_object(Hash.new(0)) do |redeemed_at, counts|
          next unless redeemed_at

          local_date = redeemed_at.in_time_zone(Time.zone).to_date
          counts[local_date] += 1
        end

      # Zero-fill every day in the window
      (range_start..range_end).map do |date|
        { date: date, count: counts_by_date[date] || 0 }
      end
    end

    def calculate_redemption_rate(scope)
      distributed = scope.count
      return 0 if distributed.zero?

      redeemed_count = CustomerVoucherRedemption.where(customer_voucher_id: scope.select(:id))
                                                .select(:customer_voucher_id)
                                                .distinct
                                                .count
      ((redeemed_count.to_f / distributed) * 100).round(2)
    end

    def parse_start_date(start_date)
      return start_date if start_date.is_a?(Date)

      Date.parse(start_date.to_s)
    rescue Date::Error, TypeError
      Time.zone.today
    end
  end
end
