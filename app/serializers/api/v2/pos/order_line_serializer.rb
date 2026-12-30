# frozen_string_literal: true

class Api::V2::Pos::OrderLineSerializer < Api::V2::BaseSerializer
  attributes :id, :name, :unit_price, :quantity, :modifiers, :note, :status, :void_reason, :total, :from_guest, :promotion
end
