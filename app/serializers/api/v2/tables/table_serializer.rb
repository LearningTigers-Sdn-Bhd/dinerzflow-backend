# frozen_string_literal: true

class Api::V2::Tables::TableSerializer < Api::V2::BaseSerializer
  attributes :table_number, :capacity, :shape, :pos_x, :pos_y, :maintenance_status

  attribute :id do |table|
    table.id
  end

  attribute :section_id do |table|
    table.section.public_id
  end

  attribute :restaurant_id do |table|
    table.section.restaurant.public_id
  end

  timestamp_attributes :created_at, :updated_at
end
