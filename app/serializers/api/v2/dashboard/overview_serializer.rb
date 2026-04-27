# frozen_string_literal: true

class Api::V2::Dashboard::OverviewSerializer < Api::V2::BaseSerializer
  attributes :metrics, :recent_restaurants
end
