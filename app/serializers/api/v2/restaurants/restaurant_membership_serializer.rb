# frozen_string_literal: true

class Api::V2::Restaurants::RestaurantMembershipSerializer < Api::V2::BaseSerializer
  attributes :role

  attribute :id do |membership|
    membership.id
  end

  attribute :restaurant_id do |membership|
    membership.restaurant.public_id
  end

  attribute :user_id do |membership|
    membership.user_id
  end

  attribute :user do |membership|
    Api::V2::Restaurants::UserSummarySerializer.new(membership.user).serializable_hash
  end

  attribute :restaurant do |membership|
    {
      id: membership.restaurant.public_id,
      name: membership.restaurant.name,
      slug: membership.restaurant.slug
    }
  end

  timestamp_attributes :created_at, :updated_at
end
