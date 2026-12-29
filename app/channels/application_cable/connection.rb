# frozen_string_literal: true

module ApplicationCable
  # The browser holds its login in an HTTP-only cookie of the frontend, so it connects with a short-lived ticket instead.
  class Connection < ActionCable::Connection::Base
    TICKET_PURPOSE = :pos_live
    TICKET_LIFETIME = 1.minute

    identified_by :restaurant_id

    def self.ticket_for(restaurant)
      verifier.generate(restaurant.id, purpose: TICKET_PURPOSE, expires_in: TICKET_LIFETIME)
    end

    def self.verifier
      Rails.application.message_verifier(TICKET_PURPOSE)
    end

    def connect
      self.restaurant_id = self.class.verifier.verified(request.params[:ticket].to_s, purpose: TICKET_PURPOSE) ||
        reject_unauthorized_connection
    end
  end
end
