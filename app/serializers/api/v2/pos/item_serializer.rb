# frozen_string_literal: true

class Api::V2::Pos::ItemSerializer < Api::V2::BaseSerializer
  attributes :id, :name, :price, :is_available, :pos_category_id, :modifier_groups, :translations

  # What it costs right now. price is the normal price.
  attribute :current_price do |item|
    (params[:pricing] || Pos::Pricing.new(item.restaurant)).price_of(item)
  end

  attribute :image_url do |item|
    next nil unless item.image.attached? && params[:base_url]

    "#{params[:base_url]}#{Rails.application.routes.url_helpers.rails_blob_path(item.image, only_path: true)}"
  end

  # Diners do not see what goes into a dish.
  attribute :recipe, if: proc { !params[:guest] } do |item|
    item.pos_recipe_lines.map do |line|
      { ingredient_id: line.pos_ingredient_id, quantity: line.quantity, group: line.modifier_group, option: line.modifier_option }
    end
  end
end
