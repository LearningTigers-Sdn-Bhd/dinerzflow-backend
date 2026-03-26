# frozen_string_literal: true

module Restaurants
  class OverviewService
    def initialize(restaurant)
      @restaurant = restaurant
    end

    def call
      {
        metrics: metrics,
        recent_activity: recent_activity
      }
    end

    private

    def metrics
      {
        bookings: feature_enabled?(:table_reservation) ? today_bookings_count : nil,
        active_vouchers: active_vouchers_count,
        new_customers: today_new_customers_count
      }
    end

    def today_bookings_count
      # Count reservations starting today
      Reservation.joins(:customer)
                 .where(customers: { restaurant_id: @restaurant.id })
                 .where(start_time: Time.current.beginning_of_day..Time.current.end_of_day)
                 .count
    end

    def active_vouchers_count
      @restaurant.vouchers.active.count
    end

    def today_new_customers_count
      @restaurant.customers.where(created_at: Time.current.beginning_of_day..Time.current.end_of_day).count
    end

    def recent_activity
      # Combine CustomerLog and CustomerVoucherRedemption
      logs = customer_logs
      redemptions = voucher_redemptions

      (logs + redemptions).sort_by { |a| a[:timestamp] }.reverse.first(10)
    end

    def customer_logs
      CustomerLog.joins(:customer)
                 .where(customers: { restaurant_id: @restaurant.id })
                 .order(created_at: :desc)
                 .limit(10)
                 .includes(:customer)
                 .map do |log|
                   {
                     type: "customer_log",
                     customer_name: log.customer.name,
                     action_name: log.action_name,
                     action_description: log.action_description,
                     timestamp: log.created_at
                   }
                 end
    end

    def voucher_redemptions
      CustomerVoucherRedemption.joins(customer_voucher: [ :customer, :voucher ])
                               .where(customer_vouchers: { customers: { restaurant_id: @restaurant.id } })
                               .order(redeemed_at: :desc)
                               .limit(10)
                               .includes(customer_voucher: [ :customer, :voucher ])
                               .map do |r|
                                 {
                                   type: "voucher_redemption",
                                   customer_name: r.customer_voucher.customer.name,
                                   voucher_name: r.customer_voucher.voucher.name,
                                   voucher_code: r.customer_voucher.voucher.code,
                                   action: "redeemed",
                                   timestamp: r.redeemed_at
                                 }
                               end
    end

    def feature_enabled?(feature_name)
      @restaurant.restaurant_features.exists?(feature: feature_name)
    end
  end
end
