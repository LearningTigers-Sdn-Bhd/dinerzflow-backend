# frozen_string_literal: true

module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :current_user

    def connect
      self.current_user = find_verified_user
    end

    private

    def find_verified_user
      token = cookies["AUTH_TOKEN"]
      reject_unauthorized_connection if token.blank?

      secret = ENV["SECRET_KEY_BASE"] || Rails.application.credentials.secret_key_base
      payload = JWT.decode(token, secret).first
      user = User.find_by(id: payload["sub"])

      reject_unauthorized_connection unless user

      user
    rescue JWT::DecodeError, ActiveRecord::RecordNotFound
      reject_unauthorized_connection
    end
  end
end
