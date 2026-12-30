# frozen_string_literal: true

# A daily time window in starts_at and ends_at, as HH:MM. Both blank means all day. 22:00 to 02:00 runs past midnight.
module PosHours
  extend ActiveSupport::Concern

  CLOCK = /\A([01]\d|2[0-3]):[0-5]\d\z/

  included do
    normalizes :starts_at, :ends_at, with: ->(time) { time.strip.presence }
    validates :starts_at, :ends_at, format: { with: CLOCK, message: "must be a time such as 17:30" }, allow_nil: true
    validate :hours_are_complete
  end

  # The day the current window started on, or nil outside it. After midnight that is yesterday.
  def window_day(now)
    return now.to_date if starts_at.nil?

    clock = now.strftime("%H:%M")
    return (now.to_date if clock >= starts_at && clock < ends_at) if starts_at < ends_at
    return now.to_date if clock >= starts_at

    now.to_date - 1 if clock < ends_at
  end

  private

  def hours_are_complete
    return if starts_at.nil? && ends_at.nil?

    errors.add(:base, "Give both a start and an end time") if starts_at.nil? || ends_at.nil?
    errors.add(:base, "Start and end time must differ") if starts_at == ends_at
  end
end
