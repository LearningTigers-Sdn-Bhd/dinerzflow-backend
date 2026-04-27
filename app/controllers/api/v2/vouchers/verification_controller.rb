# frozen_string_literal: true

module Api
  module V2
    module Vouchers
      class VerificationController < BaseController
        def show
          query = params[:query].to_s.strip
          return render_error(message: "query is required", status: :bad_request) if query.blank?

          result = redemption_service.verify(identifier: query)
          if result[:success]
            render_success(data: result[:data])
          else
            render_error(message: result[:message], status: result[:message] == "Voucher not found." ? :not_found : :unprocessable_content)
          end
        end

        private

        def redemption_service
          if params[:restaurant_id].present?
            require_restaurant!
            return if performed?

            ::Vouchers::RedemptionService.new(restaurant_id: @restaurant.public_id)
          else
            ::Vouchers::RedemptionService.new(authorized_restaurant_ids: authorized_restaurant_ids)
          end
        end
      end
    end
  end
end
