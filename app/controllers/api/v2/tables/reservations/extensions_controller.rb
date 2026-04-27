# frozen_string_literal: true

module Api
  module V2
    module Tables
      module Reservations
        class ExtensionsController < BaseController
          before_action :set_restaurant
          before_action :set_reservation

          def create
            authorize @reservation, :extend_duration?, policy_class: ::Restaurants::ReservationPolicy

            additional_minutes = params[:additional_minutes].to_i
            return render_error(message: "Additional minutes must be a positive number") if additional_minutes <= 0

            if @reservation.update(end_time: @reservation.end_time + additional_minutes.minutes)
              render_success(data: Api::V2::Tables::ReservationSerializer.new(@reservation.reload).serializable_hash)
            else
              render_error(errors: @reservation.errors)
            end
          end

          private

          def set_restaurant
            require_restaurant!
          end
        end
      end
    end
  end
end
