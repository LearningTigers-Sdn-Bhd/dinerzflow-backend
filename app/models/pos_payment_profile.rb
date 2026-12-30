# frozen_string_literal: true

# The restaurant's own Curlec (Razorpay Malaysia) account. The money goes straight to it.
class PosPaymentProfile < ApplicationRecord
  belongs_to :restaurant

  encrypts :key_secret, :webhook_secret

  normalizes :key_id, :key_secret, :webhook_secret, with: ->(value) { value.strip.presence }
  validates :key_id, format: { with: /\Arzp_(test|live)_\w+\z/, message: "must start with rzp_test_ or rzp_live_" }, allow_nil: true
  validates :key_id, :key_secret, presence: true, if: :enabled?

  def test_mode?
    key_id.to_s.start_with?("rzp_test_")
  end
end
