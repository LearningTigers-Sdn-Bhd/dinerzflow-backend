# frozen_string_literal: true

class Api::V2::Tables::SectionSerializer < Api::V2::BaseSerializer
  attributes :name, :width, :height

  attribute :id do |section|
    section.public_id
  end

  attribute :restaurant_id do |section|
    section.restaurant.public_id
  end

  attribute :tables_count do |section|
    section.tables.size
  end

  timestamp_attributes :created_at, :updated_at
end
