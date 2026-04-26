# frozen_string_literal: true

class Api::V2::Customers::CustomerTimelineEntrySerializer < Api::V2::BaseSerializer
  attributes :action_name, :action_description

  attribute :id do |entry|
    entry.id
  end

  attribute :customer_id do |entry|
    entry.customer.public_id
  end

  timestamp_attributes :created_at
end
