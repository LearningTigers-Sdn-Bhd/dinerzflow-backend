# frozen_string_literal: true

class Api::V2::Restaurants::CustomLabelSerializer < Api::V2::BaseSerializer
  attributes :label, :payload

  attribute :id do |custom_label|
    custom_label.id
  end

  timestamp_attributes :created_at, :updated_at
end
