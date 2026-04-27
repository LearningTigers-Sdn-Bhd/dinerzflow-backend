# frozen_string_literal: true

class Api::V2::Users::UserSerializer < Api::V2::BaseSerializer
  attributes :email, :name, :role

  attribute :id do |user|
    user.id # Keeping internal ID as agreed for identity models
  end

  attribute :image_url do |user, params|
    if user.image.attached?
      params ||= {}
      base_url = params[:base_url] || Alba.metadata[:base_url]
      base_url ? "#{base_url}#{Rails.application.routes.url_helpers.rails_blob_path(user.image, only_path: true)}" : nil
    end
  end

  timestamp_attributes :created_at, :updated_at
end
