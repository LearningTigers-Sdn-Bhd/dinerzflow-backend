# frozen_string_literal: true

class ReservationTable < ApplicationRecord
  belongs_to :reservation
  belongs_to :table
end
