# frozen_string_literal: true

class Api::V2::Restaurants::RestaurantFeatureSerializer < Api::V2::BaseSerializer
  attributes :feature, :config

  attribute :id do |feature|
    feature.id
  end

  attribute :enabled do |feature|
    feature.is_enabled
  end

  timestamp_attributes :created_at, :updated_at
end
