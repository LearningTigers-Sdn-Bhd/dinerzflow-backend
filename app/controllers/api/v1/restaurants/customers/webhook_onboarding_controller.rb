# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Customers
        class WebhookOnboardingController < Api::V1::BaseController
          skip_before_action :authenticate_user!

          def validate_customer
            service = ::Customers::OnboardingService.new(restaurant_id: params[:restaurant_id])
            result = service.validate_customer(phone: params[:phone])

            render json: { exists: result[:exists] }, status: :ok
          end
        end
      end
    end
  end
end
