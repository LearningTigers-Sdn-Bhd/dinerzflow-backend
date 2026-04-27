# frozen_string_literal: true

class Api::V2::ApiKeys::ApiKeySerializer < Api::V2::BaseSerializer
  attributes :name, :key_prefix

  attribute :id do |api_key|
    api_key.id
  end

  attribute :raw_token, if: ->(api_key) { api_key.raw_token.present? } do |api_key|
    api_key.raw_token
  end

  timestamp_attributes :last_used_at, :expired_at, :created_at
end
