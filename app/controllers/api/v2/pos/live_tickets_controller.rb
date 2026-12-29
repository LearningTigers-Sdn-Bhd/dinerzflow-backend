# frozen_string_literal: true

module Api
  module V2
    module Pos
      class LiveTicketsController < BaseController
        def create
          render_success(data: { ticket: ApplicationCable::Connection.ticket_for(@restaurant) }, status: :created)
        end
      end
    end
  end
end
