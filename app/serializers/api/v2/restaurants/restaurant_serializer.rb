# frozen_string_literal: true

class Api::V2::Restaurants::RestaurantSerializer < Api::V2::BaseSerializer
  attributes :name, :description, :slug, :timezone, :payment_status, :lifecycle_state

  attribute :id do |restaurant|
    restaurant.public_id
  end

  attribute :features do |restaurant|
    Api::V2::Restaurants::RestaurantFeatureSerializer.new(restaurant.enabled_restaurant_features).serializable_hash
  end

  attribute :custom_labels do |restaurant|
    Api::V2::Restaurants::CustomLabelSerializer.new(restaurant.custom_labels).serializable_hash
  end

  timestamp_attributes :created_at, :updated_at
end
