# frozen_string_literal: true

# Carries no data, only "something changed". Screens then reload through the normal, authorized API.
class PosChannel < ApplicationCable::Channel
  def self.changed(restaurant_id)
    broadcast_to(restaurant_id, { changed: true }) if restaurant_id
  rescue StandardError => e
    # A live update is a convenience. Without Redis the sale must still go through, and screens still poll.
    Rails.logger.warn("[PosChannel] #{e.class}: #{e.message}")
  end

  def subscribed
    stream_for restaurant_id
  end
end
