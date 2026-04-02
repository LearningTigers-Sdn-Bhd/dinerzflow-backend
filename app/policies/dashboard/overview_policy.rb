# frozen_string_literal: true

module Dashboard
  class OverviewPolicy < ApplicationPolicy
    def index?
      user.present?
    end
  end
end
