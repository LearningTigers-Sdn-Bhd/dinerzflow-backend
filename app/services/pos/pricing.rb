# frozen_string_literal: true

module Pos
  # The price of a dish at one moment, normally now. A dish with two promotions gets the better one, never both.
  class Pricing
    def initialize(restaurant, at: Time.current)
      now = at.in_time_zone(restaurant.timezone)
      @promotions = restaurant.pos_promotions.where(enabled: true).select { |promotion| promotion.on?(now) }
    end

    def promotion_for(item)
      @promotions.select { |promotion| promotion.pos_category_id.nil? || promotion.pos_category_id == item.pos_category_id }
                 .max_by(&:percent_off)
    end

    def price_of(item)
      promotion = promotion_for(item)
      promotion ? (item.price * (100 - promotion.percent_off) / 100).round(2) : item.price
    end
  end
end
