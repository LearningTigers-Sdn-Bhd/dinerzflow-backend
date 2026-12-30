# frozen_string_literal: true

class PosRecipeLine < ApplicationRecord
  belongs_to :pos_item
  belongs_to :pos_ingredient

  validates :quantity, numericality: { greater_than: 0, less_than: 1_000_000 }
  validate :ingredient_belongs_to_restaurant
  validate :option_is_on_the_item

  def applies_to?(modifiers)
    modifier_group.nil? ||
      modifiers.any? { |modifier| modifier["group"] == modifier_group && modifier["option"] == modifier_option }
  end

  private

  def ingredient_belongs_to_restaurant
    return if pos_ingredient.nil? || pos_ingredient.restaurant_id == pos_item.restaurant_id

    errors.add(:pos_ingredient, "must belong to the same restaurant")
  end

  def option_is_on_the_item
    return if modifier_group.nil? && modifier_option.nil?

    group = pos_item.modifier_groups.find { |candidate| candidate["name"] == modifier_group }
    return if group && group["options"].any? { |option| option["name"] == modifier_option }

    errors.add(:modifier_option, "is not an option of this dish")
  end
end
