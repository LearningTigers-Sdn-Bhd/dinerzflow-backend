# frozen_string_literal: true

class Reservation < ApplicationRecord
  include V2::PublicIdGenerator

  belongs_to :customer
  has_many :reservation_tables, dependent: :destroy
  has_many :tables, through: :reservation_tables

  # 0:pending, 1:confirmed, 2:cancelled, 3:moved, 4:seated, 5:completed/cleared
  enum :status, { pending: 0, confirmed: 1, cancelled: 2, moved: 3, seated: 4, cleared: 5 }

  validates :party_size, presence: true, numericality: { only_integer: true, greater_than: 0 }
  validates :start_time, presence: true
  validates :end_time, presence: true
  validates :status, presence: true

  validate :no_table_conflicts

  private

  def no_table_conflicts
    return if cancelled? || cleared?
    return unless start_time && end_time

    tables.each do |table|
      overlapping_reservations = table.reservations
                                      .where.not(id: id)
                                      .where.not(status: %i[cancelled cleared])
                                      .where("start_time < ? AND end_time > ?", end_time, start_time)

      if overlapping_reservations.exists?
        errors.add(:base, "Table #{table.table_number} is already booked for a portion of this time window.")
      end
    end
  end
end
