# frozen_string_literal: true

module Features
  class TableReservationConfig
    include ActiveModel::Validations

    DEFAULT_SHIFT_CONFIG = {
      "breakfast" => { start_hour: 7,  end_hour: 12, duration_mins: 45 },
      "lunch"     => { start_hour: 11, end_hour: 17, duration_mins: 60 },
      "dinner"    => { start_hour: 17, end_hour: 24, duration_mins: 75 }
    }.freeze

    attr_reader :config

    validate :config_structure_valid_for_table_reservation

    def initialize(config)
      @config = config || {}
    end

    def shift_config(shift_name)
      shift_name = shift_name.to_s.downcase
      default = DEFAULT_SHIFT_CONFIG[shift_name]
      return nil unless default

      # Breakfast is only available when period.breakfast is explicitly configured
      if shift_name == "breakfast"
        breakfast_mins = config.dig("period", "breakfast")
        return nil unless breakfast_mins.is_a?(Integer) && breakfast_mins.positive?
      end

      boundaries = config["shift_boundaries"] || {}
      period     = config["period"] || {}

      start_key = "#{shift_name}_start_hour"
      end_key   = "#{shift_name}_end_hour"

      # breakfast uses open_hour as its start
      raw_start = if shift_name == "breakfast"
                    config["open_hour"]
      else
                    boundaries[start_key]
      end
      raw_end   = boundaries[end_key]

      start_hour = parse_hour(raw_start) || default[:start_hour]
      end_hour   = parse_hour(raw_end)   || default[:end_hour]

      duration_mins = period[shift_name].is_a?(Integer) && period[shift_name].positive? ? period[shift_name] : default[:duration_mins]

      { start_hour: start_hour, end_hour: end_hour, duration_mins: duration_mins }
    end

    def shift_for(time)
      return nil unless time

      hour_value = hour_value_for(time)
      %w[breakfast lunch dinner].each do |shift_name|
        data = shift_config(shift_name)
        next unless data

        return shift_name.to_sym if within_shift_hours?(hour_value, data[:start_hour], data[:end_hour])
      end

      nil
    end

    def calculate_end_time(start_time)
      return nil unless start_time

      parsed_start = case start_time
                     when String
                       Time.zone.parse(start_time)
                     else
                       start_time&.in_time_zone
                     end
      return nil unless parsed_start

      shift_name = shift_for(parsed_start) || :lunch
      data = shift_config(shift_name)
      duration = data&.dig(:duration_mins) || 60

      parsed_start + duration.minutes
    end

    private

    def parse_hour(value)
      return nil unless value.is_a?(String) && value.match?(/\A\d{2}:\d{2}\z/)
      h, m = value.split(":").map(&:to_i)
      val = h + (m / 60.0)
      val.zero? ? 24.0 : val
    end

    def hour_value_for(time)
      local_time = time.in_time_zone
      value = local_time.hour + (local_time.min / 60.0) + (local_time.sec / 3600.0)
      value.zero? ? 24.0 : value
    end

    def within_shift_hours?(hour_value, start_hour, end_hour)
      return false if start_hour.nil? || end_hour.nil?
      return false if hour_value < start_hour

      if end_hour >= 24
        hour_value <= 24.0
      else
        hour_value < end_hour
      end
    end

    def config_structure_valid_for_table_reservation
      return if config.blank?

      period = config["period"]
      if period.present?
        %w[lunch dinner].each do |shift|
          value = period[shift]
          next if value.nil?
          unless value.is_a?(Integer) && value.positive?
            errors.add(:config, "period.#{shift} must be a positive integer (minutes)")
          end
        end

        breakfast = period["breakfast"]
        if breakfast.present?
          unless breakfast.is_a?(Integer) && breakfast.positive?
            errors.add(:config, "period.breakfast must be a positive integer (minutes)")
          end
        end
      end

      shift_boundaries = config["shift_boundaries"]
      if shift_boundaries.present?
        time_fields = %w[breakfast_end_hour lunch_start_hour lunch_end_hour dinner_start_hour dinner_end_hour]
        time_fields.each do |field|
          value = shift_boundaries[field]
          next if value.nil?
          unless value.is_a?(String) && value.match?(/\A\d{2}:\d{2}\z/)
            errors.add(:config, "shift_boundaries.#{field} must be in HH:MM format")
          end
        end
      end

      %w[open_hour close_hour].each do |field|
        value = config[field]
        next if value.nil?
        unless value.is_a?(String) && value.match?(/\A\d{2}:\d{2}\z/)
          errors.add(:config, "#{field} must be in HH:MM format")
        end
      end
    end
  end
end
