# frozen_string_literal: true

# Tells the open POS screens of a restaurant to reload.
module PosLive
  extend ActiveSupport::Concern

  included do
    after_commit { PosChannel.changed(pos_restaurant_id) }
  end

  private

  def pos_restaurant_id
    restaurant_id
  end
end
