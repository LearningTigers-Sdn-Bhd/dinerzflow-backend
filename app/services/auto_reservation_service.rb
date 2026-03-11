# frozen_string_literal: true

class AutoReservationService
  def initialize(restaurant_id:)
    @restaurant = find_restaurant(restaurant_id)
    @config = @restaurant.restaurant_features.find_by(feature: :table_reservation)&.feature_config
  end

  def book_init(phone:)
    customer = @restaurant.customers.find_by(phone: phone)
    { success: true, exists: customer.present? }
  end

  def suggest_tables(date:, shift:, time:, party_size:)
    date = Date.parse(date) rescue Date.today
    config = shift_config_for(shift)
    return { success: false, message: "Invalid shift." } unless config

    duration = config[:duration_mins].minutes
    start_time = Time.zone.parse("#{date} #{time}")
    end_time = start_time + duration

    slot_params = {
      party_size: party_size,
      start_time: start_time,
      end_time: end_time
    }

    found_tables = find_tables_for_slot(slot_params)
    if found_tables
      { success: true, table_ids: found_tables.map(&:id) }
    else
      { success: false, message: "No tables available for this time/size." }
    end
  end

  def auto_book(customer_params:, reservation_params:)
    customer = find_or_create_customer(customer_params)
    return { success: false, message: "Restaurant or customer invalid." } unless @restaurant && customer

    date = Date.parse(reservation_params[:date]) rescue Date.today
    shift = reservation_params[:shift].downcase
    config = shift_config_for(shift)

    return { success: false, message: "Invalid shift selected. Please choose Breakfast, Lunch or Dinner." } unless config

    # Determine the time range to search within the shift
    start_hour = config[:start_hour]
    end_hour   = config[:end_hour]

    # Adjust start_hour 24 to 0 (midnight next day)
    actual_start_hour = start_hour >= 24 ? 0 : start_hour

    # Adjust end_hour 24 to 23:59:59
    actual_end_hour = end_hour >= 24 ? 23 : end_hour
    actual_end_min = end_hour >= 24 ? 59 : 0

    search_start = Time.zone.local(date.year, date.month, date.day, actual_start_hour, 0, 0)
    search_end   = Time.zone.local(date.year, date.month, date.day, actual_end_hour, actual_end_min, 59)

    # If booking for today, don't search in the past
    now_with_buffer = Time.current + 30.minutes
    search_start = [ search_start, now_with_buffer ].max if date == Date.today

    # Iterate through the shift in 30-minute intervals
    current_slot_start = search_start
    duration = config[:duration_mins].minutes

    while current_slot_start + duration <= search_end
      slot_params = {
        party_size: reservation_params[:party_size],
        start_time: current_slot_start,
        end_time: current_slot_start + duration,
        notes: reservation_params[:notes]
      }

      found_tables = find_tables_for_slot(slot_params)
      return create_reservation(customer, found_tables, slot_params) if found_tables

      # Move to next slot interval (30 mins)
      current_slot_start += 30.minutes
    end

    {
      success: false,
      message: "We're sorry, but we couldn't find any available tables for #{shift.capitalize} on #{date.strftime('%B %d, %Y')}. Please try another date or shift."
    }
  rescue StandardError => e
    { success: false, message: e.message }
  end

  def fetch_active_by_phone(phone)
    customer = @restaurant.customers.find_by(phone: phone)
    active_reservations = customer&.reservations&.where(status: [ :pending, :confirmed, :seated ])
                                              &.where("start_time >= ?", Time.current.beginning_of_day)
                                              &.order(start_time: :asc)

    if customer.nil? || active_reservations.blank?
      return {
        success: false,
        message: "It looks like you don't have any active bookings with us. We'd love to have you, so please feel free to make a new reservation!"
      }
    end

    formatted_reservations = active_reservations.map do |r|
      {
        id: r.id,
        label: "#{r.start_time.strftime('%B %d, %Y')} : #{r.start_time.strftime('%H:%M')} - #{r.end_time.strftime('%H:%M')}"
      }
    end

    { success: true, data: formatted_reservations }
  end

  def cancel_booking(reservation_id)
    reservation = Reservation.joins(customer: :restaurant)
                             .where(customers: { restaurant_id: @restaurant.id })
                             .find_by(id: reservation_id)

    if reservation.nil?
      return { success: false, message: "Reservation not found." }
    end

    if reservation.update(status: :cancelled)
      start_str = reservation.start_time.strftime("%H:%M")
      date_str = reservation.start_time.strftime("%B %d, %Y")
      {
        success: true,
        message: "Your reservation for #{date_str} at #{start_str} has been successfully cancelled. We've updated our records and hope to see you again soon!"
      }
    else
      { success: false, message: "We encountered an issue while trying to cancel your reservation. Please try again or contact us directly." }
    end
  end

  private

  def find_tables_for_slot(slot_params)
    @restaurant.sections.order(:created_at).each do |section|
      available_tables = get_available_tables(section, slot_params)
      next if available_tables.empty?

      # Try best fit
      best_fit = available_tables.select { |t| t.capacity >= slot_params[:party_size].to_i }
                                 .min_by(&:capacity)

      return [ best_fit ] if best_fit

      # Try combining
      combined_tables = find_combined_tables(available_tables, slot_params)
      return combined_tables if combined_tables
    end
    nil
  end

  def find_restaurant(id)
    Restaurant.find_by(public_id: id) ||
      Restaurant.find_by(slug: id) ||
      Restaurant.find_by(id: id) ||
      raise(ActiveRecord::RecordNotFound, "Restaurant not found with id: #{id}")
  end

  # Build the runtime shift config for a given shift name, reading from DB config
  # and falling back to DEFAULT_SHIFT_CONFIG values where absent.
  def shift_config_for(shift)
    return nil unless @config
    @config.shift_config(shift)
  end

  def find_or_create_customer(params)
    customer = Customer.find_by(phone: params[:phone], restaurant: @restaurant)
    return customer if customer

    # Create new customer if not found. Name is required by DB, so fallback to "New Guest"
    Customer.create!(
      phone: params[:phone],
      restaurant: @restaurant,
      name: params[:name].presence || "New Guest",
      email: params[:email]
    )
  end

  def get_available_tables(section, params)
    start_time = params[:start_time]
    end_time = params[:end_time]

    occupied_table_ids = Table.joins(:reservations)
                              .where(section_id: section.id)
                              .where(reservations: { status: [ 0, 1, 4 ] }) # pending, confirmed, seated
                              .where("reservations.start_time < ? AND reservations.end_time > ?", end_time, start_time)
                              .distinct
                              .pluck(:id)

    section.tables.where.not(id: occupied_table_ids).where(maintenance_status: false)
  end

  def find_combined_tables(available_tables, params)
    tables = available_tables.sort_by { |t| -t.capacity }

    tables.each do |anchor|
      current_tables = [ anchor ]
      current_capacity = anchor.capacity

      others = tables.reject { |t| t.id == anchor.id }
                     .sort_by { |t| distance(anchor, t) }

      others.each do |t|
        break if current_capacity >= params[:party_size].to_i
        current_tables << t
        current_capacity += t.capacity
      end

      if current_capacity >= params[:party_size].to_i
        return current_tables
      end
    end

    nil
  end

  def distance(t1, t2)
    Math.sqrt(((t1.pos_x || 0) - (t2.pos_x || 0))**2 + ((t1.pos_y || 0) - (t2.pos_y || 0))**2)
  end

  def create_reservation(customer, tables, params)
    Reservation.transaction do
      reservation = Reservation.create!(
        customer: customer,
        party_size: params[:party_size],
        start_time: params[:start_time],
        end_time: params[:end_time],
        notes: params[:notes],
        status: :confirmed
      )

      tables.each do |table|
        ReservationTable.create!(reservation: reservation, table: table)
      end

      start_str = reservation.start_time.strftime("%H:%M")
      end_str = reservation.end_time.strftime("%H:%M")
      date_str = reservation.start_time.strftime("%B %d, %Y")

      {
        success: true,
        reservation: reservation,
        message: "Your booking for #{date_str} from #{start_str} to #{end_str} has been confirmed. We look forward to serving you!"
      }
    end
  rescue StandardError => e
    { success: false, message: e.message }
  end
end
