# frozen_string_literal: true

module PosIntegrations
  module Webhooks
    class StrategyFactory
      STRATEGIES = {
        "loyverse" => LoyverseStrategy
        # "eats365" => Eats365Strategy,
      }.freeze

      def self.build(brand, restaurant, request)
        strategy_class = STRATEGIES[brand.to_s]
        raise Errors::UnsupportedBrandError, "Unsupported POS brand: #{brand}" unless strategy_class

        strategy_class.new(restaurant, request)
      end
    end
  end
end
