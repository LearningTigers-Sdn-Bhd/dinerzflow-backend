# frozen_string_literal: true

# Shared helper for computing a Time range from a shift name + date + config.
# Include in any controller that needs to filter by breakfast/lunch/dinner shift.
#
# Expects the including controller to expose a `@config` instance variable that
# responds to `#shift_config(shift_name)` (i.e. a Features::TableReservationConfig).
module ShiftHelpers
  extend ActiveSupport::Concern

  private

  def restaurant_day_range_for(date)
    day_start = Time.zone.local(date.year, date.month, date.day, 0, 0, 0)
    day_start..day_start.end_of_day
  end

  def utc_range_for(local_range)
    local_range.begin.utc..local_range.end.utc
  end

  # Returns a Range of Time objects covering the requested shift on the given
  # date, or nil when the shift is unknown / not configured.
  def shift_time_range_for(date, shift)
    return nil unless @config

    data = @config.shift_config(shift)
    return nil unless data

    start_hour = data[:start_hour]
    end_hour   = data[:end_hour]
    return nil if start_hour.nil? || end_hour.nil?

    # Rails' Time.zone.local raises on hour >= 24; cap midnight-crossing shifts.
    actual_start_hour = start_hour >= 24 ? 0 : start_hour

    actual_end_hour = end_hour >= 24 ? 23 : end_hour
    actual_end_min  = end_hour >= 24 ? 59 : 0
    actual_end_sec  = end_hour >= 24 ? 59 : 0

    begin
      Time.zone.local(date.year, date.month, date.day, actual_start_hour, 0, 0)..
        Time.zone.local(date.year, date.month, date.day, actual_end_hour, actual_end_min, actual_end_sec)
    rescue ArgumentError
      nil
    end
  end
end
