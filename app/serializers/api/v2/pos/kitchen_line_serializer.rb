# frozen_string_literal: true

class Api::V2::Pos::KitchenLineSerializer < Api::V2::BaseSerializer
  attributes :id, :name, :quantity, :modifiers, :note, :status

  attribute :station do |line|
    line.pos_item&.pos_category&.station
  end

  attribute :order do |line|
    {
      id: line.pos_order.public_id,
      number: line.pos_order.number,
      daily_number: line.pos_order.daily_number,
      order_type: line.pos_order.order_type,
      note: line.pos_order.note,
      table_number: line.pos_order.table&.table_number
    }
  end

  timestamp_attributes :sent_at
end
