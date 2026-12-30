# frozen_string_literal: true

# One refund through the gateway. It is saved before the gateway is asked, so a lost answer can never lead to a second refund.
class PosOnlineRefund < ApplicationRecord
  include V2::PublicIdGenerator

  belongs_to :restaurant
  belongs_to :pos_order
  belongs_to :pos_payment
  belongs_to :pos_register, optional: true
  belongs_to :user

  # sent: asked, answer unknown. accepted: the gateway took it, the bill does not show it yet. recorded: on the bill,
  # the gateway is still working. bounced: on the bill, but the customer did not get the money. handled: staff
  # said how the customer got it.
  enum :status, { sent: 0, accepted: 1, recorded: 2, processed: 3, refused: 4, bounced: 5, handled: 6 }

  # We ask the gateway only during the first hour. After that a person decides, and nothing of ours may still send money.
  # The gap between the two is much longer than a request can take.
  ASK_FOR = 1.hour
  STAFF_AFTER = ASK_FOR + 5.minutes
  # A bank needs up to a week.
  SLOW_AFTER = 14.days

  # Money that is or may be on its way, and is not on the bill yet.
  scope :underway, -> { where(status: [ :sent, :accepted ]) }
  scope :needs_staff, -> { bounced.or(underway.where(created_at: ..STAFF_AFTER.ago)).or(recorded.where(created_at: ..SLOW_AFTER.ago)) }

  def may_ask?
    sent? && created_at > ASK_FOR.ago
  end

  def needs_staff?
    bounced? || ((sent? || accepted?) && created_at <= STAFF_AFTER.ago) || (recorded? && created_at <= SLOW_AFTER.ago)
  end
end
