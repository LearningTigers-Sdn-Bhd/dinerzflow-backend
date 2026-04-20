# frozen_string_literal: true

class AutoReservationService
  RESERVATION_CREATED_POINTS = 50

  def initialize(restaurant_id:)
    @restaurant = find_restaurant(restaurant_id)
    @config = @restaurant.restaurant_features.find_by(feature: :table_reservation)&.feature_config
    @onboarding_service = Customers::OnboardingService.new(restaurant_id: restaurant_id)
  end

  def book_init(phone:)
    result = @onboarding_service.validate_customer(phone: phone)
    { success: true, exists: result[:exists], message: result[:message] }
  end

  def suggest_tables(date:, shift:, time:, party_size:)
    date = Date.parse(date) rescue Time.zone.today
    config = shift_config_for(shift)
    return { success: false, message: "Invalid shift." } unless config

    start_time = Time.zone.parse("#{date} #{time}")
    end_time = @config.calculate_end_time(start_time)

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

    date = Date.parse(reservation_params[:date]) rescue Time.zone.today

    # Consolidate preferred times into one. Mini-forms might send different keys per shift.
    preferred_time = reservation_params[:preferred_time].presence ||
                     reservation_params[:breakfast_preferred_time].presence ||
                     reservation_params[:lunch_preferred_time].presence ||
                     reservation_params[:dinner_preferred_time].presence

    # If preferred_time is provided, it overrides the shift selection
    if preferred_time.present?
      # Try to find the shift based on preferred_time
      start_time_val = Time.zone.parse("#{date} #{preferred_time}")
      shift = @config.shift_for(start_time_val) || reservation_params[:shift]&.downcase || "lunch"
    else
      shift = reservation_params[:shift]&.downcase || "lunch"
    end

    config = shift_config_for(shift)
    return { success: false, message: "Invalid shift selected. Please choose Breakfast, Lunch or Dinner." } unless config

    # Calculate search start/end times precisely
    start_hour_float = config[:start_hour]
    end_hour_float   = config[:end_hour]

    search_start = Time.zone.parse("#{date} #{format_float_hour(start_hour_float)}")
    search_end   = Time.zone.parse("#{date} #{format_float_hour(end_hour_float)}")

    # --- EXACT MATCH FLOW (preferred_time provided) ---
    if preferred_time.present?
      requested_start = Time.zone.parse("#{date} #{preferred_time}")
      abs_start = Time.zone.parse("#{date} #{@config.config["open_hour"] || "07:00"}")
      abs_end   = Time.zone.parse("#{date} #{@config.config["close_hour"] || "23:59"}")
      abs_end  += 1.day if abs_end <= abs_start

      # 1. Validation
      validation = validate_slot(requested_start, abs_start, abs_end, date)
      return validation unless validation[:success]

      # 2. Availability check
      slot_params = {
        party_size: reservation_params[:party_size],
        start_time: requested_start,
        end_time: @config.calculate_end_time(requested_start),
        notes: reservation_params[:notes]
      }

      found_tables = find_tables_for_slot(slot_params)
      if found_tables
        return create_reservation(customer, found_tables, slot_params)
      else
        # Try to find the nearest available slots
        step_mins = config[:duration_mins] || 60
        suggestions = []

        [ -step_mins, step_mins ].each do |offset|
          candidate_start = requested_start + offset.minutes

          # Validate candidate boundaries and availability
          next unless validate_slot(candidate_start, abs_start, abs_end, date)[:success]

          candidate_params = slot_params.merge(
            start_time: candidate_start,
            end_time: @config.calculate_end_time(candidate_start)
          )

          suggestions << candidate_start if find_tables_for_slot(candidate_params)
        end

        if suggestions.any?
          if suggestions.size > 1
            header = "Unfortunately there is no table available for the requested time. There are available tables on the below slots. Please select one if suitable:"
          else
            header = "Unfortunately there is no table available for the requested time. There is an available table on the below slot. Please select if suitable:"
          end

          message = "#{header}\n"
          suggestions.each do |time_obj|
            message += "- #{format_full_date(time_obj)} on #{time_obj.strftime('%H:%M')}\n"
          end
          return { success: false, message: message.strip }
        else
          return {
            success: false,
            message: "I'm sorry, but we don't have any tables available at exactly *#{preferred_time}* on *#{date.strftime('%B %d, %Y')}*. Please try another time or date."
          }
        end
      end
    end

    # --- SEARCH FLOW (no preferred_time, find first available) ---
    # If booking for today, don't search in the past
    now_with_buffer = Time.current + 30.minutes
    search_start = [ search_start, now_with_buffer ].max if date == Time.zone.today

    # Iterate through the shift in 15-minute intervals
    current_slot_start = search_start

    while (end_time = @config.calculate_end_time(current_slot_start)) && end_time <= search_end
      slot_params = {
        party_size: reservation_params[:party_size],
        start_time: current_slot_start,
        end_time: end_time,
        notes: reservation_params[:notes]
      }

      found_tables = find_tables_for_slot(slot_params)
      return create_reservation(customer, found_tables, slot_params) if found_tables

      # Move to next slot interval (15 mins)
      current_slot_start += 15.minutes
    end

    {
      success: false,
      message: "We're sorry, but we couldn't find any available tables for *#{shift.capitalize}* on *#{date.strftime('%B %d, %Y')}*. Please try another date or shift."
    }
  rescue StandardError => e
    { success: false, message: e.message }
  end

  def format_float_hour(float_hour)
    h = float_hour.to_i
    m = ((float_hour - h) * 60).round
    # Handle 24.0 or more
    if h >= 24
      h = 23
      m = 59
    end
    "#{format('%02d', h)}:#{format('%02d', m)}"
  end

  def ordinal_suffix(day)
    if (11..13).include?(day % 100)
      "th"
    else
      case day % 10
      when 1 then "st"
      when 2 then "nd"
      when 3 then "rd"
      else "th"
      end
    end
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

  def validate_slot(start_time, abs_start, abs_end, date)
    # 1. Past check
    if date == Time.zone.today && start_time < (Time.current + 30.minutes)
      return { success: false, message: "We can't book a table in the past! Please choose a *future time*." }
    end

    # 2. Boundary check
    if start_time < abs_start
      return { success: false, message: "I'm sorry, but we are not open yet at *#{start_time.strftime('%H:%M')}*. Our operating hours start at #{@config.config["open_hour"]}." }
    end

    end_time = @config.calculate_end_time(start_time)
    if end_time > abs_end
      duration = ((end_time - start_time) / 60).to_i
      return {
        success: false,
        message: "I'm sorry, but we close at #{@config.config["close_hour"]}. A #{duration}-minute stay starting at *#{start_time.strftime('%H:%M')}* would exceed our operating hours."
      }
    end

    { success: true }
  end

  def format_full_date(time_obj)
    day_name = time_obj.strftime("%A")
    day_num = time_obj.day
    ordinal_day = "#{day_num}#{ordinal_suffix(day_num)}"
    month_year = time_obj.strftime("%B %Y")
    "#{day_name}, #{ordinal_day} #{month_year}"
  end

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
    @onboarding_service.find_or_create_customer(
      phone: params[:phone],
      name: params[:name],
      email: params[:email],
      age: params[:age],
      gender: params[:gender]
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
      reservation = Reservation.new(
        customer: customer,
        party_size: params[:party_size],
        start_time: params[:start_time],
        end_time: params[:end_time],
        notes: params[:notes],
        status: :confirmed
      )
      reservation.tables = tables
      reservation.save!

      Customers::LoyaltyPointsService.new(customer: customer).earn_points_once(
        points: RESERVATION_CREATED_POINTS,
        event: "reservation_created",
        source: reservation,
        note: "Reservation created",
        metadata: { "reservation_id" => reservation.id }
      )

      start_str = reservation.start_time.strftime("%H:%M")
      end_str = reservation.end_time.strftime("%H:%M")

      message = <<~MSG
        Thank you for your patience. Your booking is successful. Please refer on the detail below.

        *Customer Name* : #{customer.name}
        *No. of pax* : #{reservation.party_size}
        *Date* : #{format_full_date(reservation.start_time)}
        *Time* : #{start_str} - #{end_str}
      MSG

      if reservation.notes.present?
        message += "\n*Special Notes* : #{reservation.notes}\n"
      end

      message += "\nWe look forward to serving you!"

      {
        success: true,
        reservation: reservation,
        message: message.strip
      }
    end
  rescue StandardError => e
    { success: false, message: e.message }
  end
end
