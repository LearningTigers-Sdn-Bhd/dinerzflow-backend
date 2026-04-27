# frozen_string_literal: true

module Api
  module V2
    module Webhooks
      class OnboardingController < BaseController
        def validate_customer
          phone = params[:phone].to_s.strip
          return render_error(message: "phone is required", status: :bad_request) if phone.blank?

          result = onboarding_service.validate_customer(phone: phone)
          render_success(data: result.except(:customer))
        end

        def register
          phone = params[:phone].to_s.strip
          return render_error(message: "phone is required", status: :bad_request) if phone.blank?

          result = onboarding_service.register_customer(
            phone: phone,
            name: params[:name],
            email: params[:email],
            age: params[:age],
            gender: params[:gender],
            birth_date: params[:birth_date],
            labels: params[:labels]
          )

          if result[:success]
            render_success(data: result.except(:success, :message))
          else
            render_error(message: result[:message], status: :unprocessable_content)
          end
        end

        def customer_review
          phone = params[:phone].to_s.strip
          return render_error(message: "phone is required", status: :bad_request) if phone.blank?

          customer = @restaurant.customers.find_by(phone: phone)
          return render_error(message: "Customer not found.", status: :not_found) unless customer

          result = onboarding_service.update_customer_review(
            customer_public_id: customer.public_id,
            message: params[:message],
            proof_img_url: params[:proof_img_url],
            star: params[:star]
          )

          if result[:success]
            render_success(data: result.except(:success, :message))
          else
            render_error(message: result[:message], status: result[:message] == "Customer not found." ? :not_found : :unprocessable_content)
          end
        end

        private

        def onboarding_service
          @onboarding_service ||= ::Customers::OnboardingService.new(restaurant_id: @restaurant.public_id)
        end
      end
    end
  end
end
