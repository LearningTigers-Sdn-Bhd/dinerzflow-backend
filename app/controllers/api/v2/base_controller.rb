# frozen_string_literal: true

module Api
  module V2
    class BaseController < ApplicationController
      include Api::V2::StandardResponders
      include DatetimeContract
      include RequestAuthenticator

      wrap_parameters format: [ :json, :multipart_form ]

      # Standardize error responses
      rescue_from ActionController::ParameterMissing, with: :handle_parameter_missing
      rescue_from ActiveRecord::RecordNotFound, with: :handle_not_found
      rescue_from ActiveRecord::RecordInvalid, with: :handle_record_invalid
      rescue_from Pundit::NotAuthorizedError, with: :handle_unauthorized_action

      private

      def handle_parameter_missing(exception)
        render_error(
          message: "Missing parameter: #{exception.param}",
          status: :bad_request
        )
      end

      def handle_not_found(exception)
        render_error(
          message: "#{exception.model} not found",
          status: :not_found
        )
      end

      def handle_record_invalid(exception)
        render_error(
          errors: exception.record.errors,
          status: :unprocessable_content
        )
      end

      def handle_unauthorized_action
        render_error(
          message: "You are not authorized to perform this action.",
          status: :forbidden
        )
      end
    end
  end
end
