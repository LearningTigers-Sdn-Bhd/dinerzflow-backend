# frozen_string_literal: true

module Pos
  # Finds and signs up members at the till, by phone number.
  class MemberService
    MIN_DIGITS = 8

    def initialize(restaurant)
      @restaurant = restaurant
    end

    # Phones are stored as they were typed over the years: 012-345 6789, +60123456789 or 60123456789.
    def find(phone)
      digits = normalize(phone)
      @restaurant.customers.kept.where(lifecycle_state: "active")
                 .where("regexp_replace(regexp_replace(phone, '\\D', '', 'g'), '^0', '60') = ?", digits)
                 .order(:id).first
    end

    def register(phone:, name:)
      raise Error, "Enter the customer's name." if name.blank?

      @restaurant.with_lock do
        find(phone) || @restaurant.customers.create!(name: name.strip, phone: "+#{normalize(phone)}")
      end
    end

    private

    # Malaysian numbers without a country code start with 0.
    def normalize(phone)
      digits = phone.to_s.gsub(/\D/, "").sub(/\A0/, "60")
      raise Error, "Enter the full phone number." if digits.size < MIN_DIGITS

      digits
    end
  end
end
