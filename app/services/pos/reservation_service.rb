# frozen_string_literal: true

module Pos
  # Bookings as the till sees them: who comes next to which table, and seating them.
  class ReservationService
    # A late party keeps its table on the screen for this long.
    LATE_BY = 1.hour

    def initialize(restaurant, user:)
      @restaurant = restaurant
      @user = user
    end

    # Until the end of the business day.
    def upcoming
      return Reservation.none unless @restaurant.enabled_restaurant_features.exists?(feature: :table_reservation)

      now = Time.current.in_time_zone(@restaurant.timezone)
      day_ends = (now - OrderService::DAY_STARTS_AT).to_date.tomorrow.in_time_zone(@restaurant.timezone) + OrderService::DAY_STARTS_AT
      waiting.where(start_time: (now - LATE_BY)..day_ends).includes(:customer, :tables).order(:start_time, :id)
    end

    # Opens the bill for the party and marks the booking as seated, both or neither.
    def seat(id, table:)
      Reservation.transaction do
        reservation = waiting.lock("FOR UPDATE OF reservations").find_by(public_id: id)
        raise Error, "This booking was already seated or cancelled." unless reservation
        raise Error, "This booking is for another table." unless table && reservation.tables.include?(table)
        raise Error, reservation.errors.full_messages.to_sentence unless reservation.update(status: :seated)

        order = OrderService.create(
          restaurant: @restaurant, user: @user, order_type: "dine_in", table: table, guests: reservation.party_size, note: reservation.notes.presence,
          reuse_empty: true
        )
        order.update!(customer: reservation.customer, guests: reservation.party_size)
        # The same points as seating the booking on the reservations page.
        ::Customers::LoyaltyPointsService.new(customer: reservation.customer).trigger_action(
          :reservation_seated, source: reservation, note: "Reservation seated", metadata: { "reservation_id" => reservation.public_id }
        )
        order
      end
    end

    private

    def waiting
      Reservation.where(status: [ :pending, :confirmed ], customer: @restaurant.customers)
    end
  end
end
