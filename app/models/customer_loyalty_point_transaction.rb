# frozen_string_literal: true

class CustomerLoyaltyPointTransaction < ApplicationRecord
  TRANSACTION_TYPES = %w[earned redeemed expired adjusted].freeze
  REFERENCE_ID_LENGTH = 10
  REFERENCE_ID_ALPHABET = [ ("A".."Z"), ("0".."9") ].flat_map(&:to_a).freeze

  before_validation :assign_reference_id, on: :create

  belongs_to :customer
  belongs_to :source, polymorphic: true, optional: true

  validates :points, numericality: { only_integer: true, greater_than: 0 }
  validates :reference_id, presence: true, uniqueness: true
  validates :transaction_type, presence: true, inclusion: { in: TRANSACTION_TYPES }
  validates :metadata, exclusion: { in: [ nil ] }

  private

  def assign_reference_id
    return if reference_id.present?

    self.reference_id = loop do
      candidate = "ref-#{Array.new(REFERENCE_ID_LENGTH) { REFERENCE_ID_ALPHABET.sample(random: SecureRandom) }.join}"
      break candidate unless self.class.exists?(reference_id: candidate)
    end
  end
end
