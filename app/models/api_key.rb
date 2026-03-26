# frozen_string_literal: true

class ApiKey < ApplicationRecord
  belongs_to :user

  # Rails 7+ built-in encryption
  encrypts :token_encrypted

  validates :name, presence: true
  validates :token_encrypted, presence: true
  validates :token_digest, presence: true, uniqueness: true
  validates :key_prefix, presence: true

  before_validation :generate_token, on: :create

  attr_accessor :raw_token

  def self.authenticate(token)
    return nil if token.blank?

    digest = digest_token(token)
    find_by(token_digest: digest)
  end

  def self.digest_token(token)
    OpenSSL::HMAC.hexdigest("SHA256", Rails.application.key_generator.generate_key("api_key_digest"), token)
  end

  def expired?
    expired_at.present? && expired_at < Time.current
  end

  private

  def generate_token
    return if token_encrypted.present?

    @raw_token = "df_sk_live_#{SecureRandom.hex(16)}"
    self.token_encrypted = @raw_token
    self.token_digest = self.class.digest_token(@raw_token)
    self.key_prefix = @raw_token[0..14] # df_sk_live_ + 4 chars
  end
end
