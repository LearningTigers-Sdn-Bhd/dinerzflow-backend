# frozen_string_literal: true

module Api
  module V2
    module Pos
      class ReservationsController < BaseController
        def index
          render_success(data: ::Pos::ReservationService.new(@restaurant, user: current_user).upcoming.map do |reservation|
            {
              id: reservation.public_id, name: reservation.customer.name, party_size: reservation.party_size, notes: reservation.notes,
              start_time: reservation.start_time.iso8601, table_ids: reservation.tables.map(&:id)
            }
          end)
        end
      end
    end
  end
end
