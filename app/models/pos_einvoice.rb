# frozen_string_literal: true

# One document sent to LHDN MyInvois.
class PosEinvoice < ApplicationRecord
  CANCEL_WINDOW = 72.hours

  belongs_to :restaurant
  belongs_to :pos_order, optional: true
  belongs_to :original, class_name: "PosEinvoice", optional: true
  has_many :notes, class_name: "PosEinvoice", foreign_key: :original_id, dependent: :nullify, inverse_of: :original
  has_many :covered_orders, class_name: "PosOrder", dependent: :nullify
  has_many :covered_refunds, class_name: "PosPayment", dependent: :nullify

  # Buyers give an identity number and address.
  serialize :buyer, coder: JSON
  encrypts :buyer

  enum :kind, { individual: 0, consolidated: 1, refund_note: 2 }
  enum :status, { pending: 0, submitted: 1, valid: 2, invalid: 3, cancelled: 4 }, prefix: :status

  scope :active, -> { where(status: [ :pending, :submitted, :valid ]) }

  def cancellable?
    status_valid? && validated_at.present? && validated_at > CANCEL_WINDOW.ago && notes.active.none?
  end

  def share_url
    return unless status_valid? && uuid && long_id

    "#{Pos::Einvoicing::Client.portal_url(restaurant.pos_einvoice_profile&.environment)}/#{uuid}/share/#{long_id}"
  end
end
