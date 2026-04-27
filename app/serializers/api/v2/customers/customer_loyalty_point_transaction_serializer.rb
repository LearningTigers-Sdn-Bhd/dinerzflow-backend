# frozen_string_literal: true

class Api::V2::Customers::CustomerLoyaltyPointTransactionSerializer < Api::V2::BaseSerializer
  attributes :reference_id, :transaction_type, :points, :note, :metadata

  attribute :id do |transaction|
    transaction.id
  end

  attribute :customer_id do |transaction|
    transaction.customer.public_id
  end

  timestamp_attributes :created_at
end
