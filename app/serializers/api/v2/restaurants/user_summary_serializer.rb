# frozen_string_literal: true

class Api::V2::Restaurants::UserSummarySerializer < Api::V2::BaseSerializer
  attributes :name, :email, :phone_number, :role

  attribute :id do |user|
    user.id
  end
end
