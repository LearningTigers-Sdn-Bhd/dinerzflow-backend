# frozen_string_literal: true

class Api::V2::Pos::CategorySerializer < Api::V2::BaseSerializer
  attributes :id, :name, :position

  attribute :items do |category|
    Api::V2::Pos::ItemSerializer.new(category.pos_items.sort_by { |item| item.name.downcase }, params: params).serializable_hash
  end
end
