# frozen_string_literal: true

class Api::V2::Users::UserSessionSerializer < Api::V2::BaseSerializer
  attributes :token, :ip_address, :user_agent

  attribute :id do |session|
    session.id
  end

  timestamp_attributes :last_active_at, :expires_at, :created_at
end
