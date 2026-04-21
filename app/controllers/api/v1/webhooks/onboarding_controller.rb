# frozen_string_literal: true

module Api
  module V1
    module Webhooks
      class OnboardingController < Api::V1::Webhooks::BaseController
        def validate_customer
          service = ::Customers::OnboardingService.new(restaurant_id: params[:restaurant_public_id])
          result = service.validate_customer(phone: params[:phone])

          render json: result.except(:customer), status: :ok
        end

        def register
          service = ::Customers::OnboardingService.new(restaurant_id: params[:restaurant_public_id])
          result = service.register_customer(
            phone: params[:phone],
            name: params[:name],
            email: params[:email],
            age: params[:age],
            gender: params[:gender],
            birth_date: params[:birth_date],
            labels: params[:labels]
          )

          render json: result, status: :ok
        end

        def customer_review
          if params[:customer_public_id].blank?
            render json: { success: false, message: "customer_public_id is required." }, status: :ok
            return
          end

          service = ::Customers::OnboardingService.new(restaurant_id: params[:restaurant_public_id])
          result = service.update_customer_review(
            customer_public_id: params[:customer_public_id],
            message: params[:message],
            proof_img_url: params[:proof_img_url],
            star: params[:star]
          )

          render json: result, status: :ok
        end
      end
    end
  end
end
