# frozen_string_literal: true

class Api::V2::Tables::ReservationSerializer < Api::V2::BaseSerializer
  attributes :party_size, :status, :notes

  attribute :id do |reservation|
    reservation.public_id
  end

  attribute :restaurant_id do |reservation|
    reservation.customer.restaurant.public_id
  end

  attribute :customer do |reservation|
    {
      id: reservation.customer.public_id,
      name: reservation.customer.name
    }
  end

  attribute :start_time do |reservation|
    reservation.start_time&.utc&.iso8601
  end

  attribute :end_time do |reservation|
    reservation.end_time&.utc&.iso8601
  end

  attribute :tables do |reservation|
    reservation.tables.map do |table|
      {
        id: table.id,
        table_number: table.table_number,
        section_id: table.section.public_id
      }
    end
  end

  timestamp_attributes :created_at, :updated_at
end
