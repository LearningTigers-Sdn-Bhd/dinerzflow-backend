# frozen_string_literal: true

class Api::V2::Customers::CustomerReviewSerializer < Api::V2::BaseSerializer
  attributes :message, :proof_img_url, :star

  attribute :id do |review|
    review.id
  end

  attribute :customer_id do |review|
    review.customer.public_id
  end

  timestamp_attributes :completed_at, :created_at, :updated_at
end
