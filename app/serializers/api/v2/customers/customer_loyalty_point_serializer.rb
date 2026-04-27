# frozen_string_literal: true

class Api::V2::Customers::CustomerLoyaltyPointSerializer < Api::V2::BaseSerializer
  attributes :current_points, :lifetime_earned_points, :lifetime_redeemed_points, :lifetime_expired_points

  attribute :customer_id do |summary|
    summary.customer.public_id
  end
end
