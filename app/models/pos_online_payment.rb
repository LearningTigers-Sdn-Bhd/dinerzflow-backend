# frozen_string_literal: true

# One try to pay a bill, or a part of it, through the gateway. It becomes a PosPayment once the money arrived.
class PosOnlinePayment < ApplicationRecord
  include V2::PublicIdGenerator

  belongs_to :restaurant
  belongs_to :pos_order
  belongs_to :pos_register, optional: true
  belongs_to :user, optional: true

  # unapplied: the money arrived, but the bill could not take it. Staff must act. handled: they did.
  enum :status, { pending: 0, paid: 1, expired: 2, cancelled: 3, unapplied: 4, handled: 5 }
end
