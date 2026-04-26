# frozen_string_literal: true

module Api
  module V2
    module Public
      class BaseController < Api::V2::BaseController
        skip_before_action :authenticate_request!
      end
    end
  end
end
