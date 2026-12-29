# frozen_string_literal: true

class Api::V2::Pos::IngredientSerializer < Api::V2::BaseSerializer
  attributes :id, :name, :unit, :stock, :low_stock_threshold, :unit_cost

  attribute :is_low do |ingredient|
    ingredient.low?
  end
end
