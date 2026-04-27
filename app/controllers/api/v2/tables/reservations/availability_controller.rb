# frozen_string_literal: true

module Api
  module V2
    module Tables
      module Reservations
        class AvailabilityController < BaseController
          before_action :set_restaurant

          def index
            authorize @restaurant, :suggest_tables?, policy_class: ::Restaurants::ReservationPolicy

            result = AutoReservationService.new(restaurant_id: @restaurant.public_id).suggest_tables(
              date: params[:date],
              shift: params[:shift],
              time: params[:time],
              party_size: params[:party_size].to_i
            )

            if result[:success]
              render_success(data: { table_ids: result[:table_ids] })
            else
              render_error(message: result[:message])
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
