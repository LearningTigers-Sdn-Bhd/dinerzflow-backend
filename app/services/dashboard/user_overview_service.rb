# frozen_string_literal: true

module Dashboard
  class UserOverviewService
    RECENT_RESTAURANTS_LIMIT = 5

    def initialize(user)
      @user = user
    end

    def call
      restaurant_scope = scoped_restaurants
      restaurant_ids = restaurant_scope.pluck(:id)

      {
        metrics: build_metrics(restaurant_ids),
        recent_restaurants: build_recent_restaurants(restaurant_scope)
      }
    end

    private

    attr_reader :user

    def scoped_restaurants
      if user.super_admin?
        Restaurant.kept
      else
        Restaurant.kept
                  .joins(:restaurant_users)
                  .where(restaurant_users: { user_id: user.id })
                  .distinct
      end
    end

    def build_metrics(restaurant_ids)
      return empty_metrics if restaurant_ids.empty?

      {
        total_restaurants: restaurant_ids.size,
        weekly_bookings: weekly_bookings_count(restaurant_ids),
        active_vouchers: Voucher.lifecycle_active.where(restaurant_id: restaurant_ids).count,
        unread_alerts: 0
      }
    end

    def build_recent_restaurants(restaurant_scope)
      restaurants = restaurant_scope.order(updated_at: :desc).limit(RECENT_RESTAURANTS_LIMIT)
      restaurant_ids = restaurants.map(&:id)

      return [] if restaurant_ids.empty?

      role_by_restaurant_id = RestaurantUser.where(user_id: user.id, restaurant_id: restaurant_ids).pluck(:restaurant_id, :role).to_h

      customer_counts = Customer.kept.where(restaurant_id: restaurant_ids).group(:restaurant_id).count
      voucher_counts = Voucher.lifecycle_active.where(restaurant_id: restaurant_ids).group(:restaurant_id).count
      reservation_counts = today_reservations_by_restaurant(restaurant_ids)

      restaurants.map do |restaurant|
        {
          public_id: restaurant.public_id,
          name: restaurant.name,
          role: role_for_restaurant(restaurant.id, role_by_restaurant_id),
          total_customers: customer_counts[restaurant.id] || 0,
          total_vouchers: voucher_counts[restaurant.id] || 0,
          today_reservations: reservation_counts[restaurant.id] || 0
        }
      end
    end

    def role_for_restaurant(restaurant_id, role_by_restaurant_id)
      role_by_restaurant_id[restaurant_id] || (user.super_admin? ? "super_admin" : "member")
    end

    def today_reservations_by_restaurant(restaurant_ids)
      Reservation.joins(:customer)
                 .where(customers: { restaurant_id: restaurant_ids })
                 .where(start_time: Time.current.all_day)
                 .where.not(status: :cancelled)
                 .group("customers.restaurant_id")
                 .count
    end

    def weekly_bookings_count(restaurant_ids)
      Reservation.joins(:customer)
                 .where(customers: { restaurant_id: restaurant_ids })
                 .where(start_time: Time.current.all_week)
                 .where.not(status: :cancelled)
                 .count
    end

    def empty_metrics
      {
        total_restaurants: 0,
        weekly_bookings: 0,
        active_vouchers: 0,
        unread_alerts: 0
      }
    end
  end
end
