# frozen_string_literal: true

module Api
  module V2
    module Tables
      module Reservations
        class BaseController < Api::V2::Tables::BaseController
          private

          def authorized_reservations_scope
            policy_scope(Reservation, policy_scope_class: ::Restaurants::ReservationPolicy::Scope)
              .joins(customer: :restaurant)
              .where(customers: { restaurant_id: @restaurant.id })
          end

          def set_reservation
            @reservation = authorized_reservations_scope.includes(:customer, :tables).find_by!(public_id: params[:id])
          end

          def award_reservation_points(reservation, event_action, note:)
            ::Customers::LoyaltyPointsService.new(customer: reservation.customer).trigger_action(
              event_action,
              source: reservation,
              note: note,
              metadata: { "reservation_id" => reservation.public_id }
            )
          end
        end
      end
    end
  end
end
