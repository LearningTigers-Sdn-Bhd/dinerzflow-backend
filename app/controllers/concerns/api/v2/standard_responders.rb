# frozen_string_literal: true

module Api
  module V2
    module StandardResponders
      extend ActiveSupport::Concern

      private

      def render_success(data: nil, meta: {}, status: :ok)
        render json: {
          data: data,
          meta: meta,
          errors: nil
        }, status: status
      end

      def render_error(message: nil, errors: [], status: :unprocessable_content)
        formatted_errors = if errors.is_a?(ActiveModel::Errors)
          format_active_model_errors(errors)
        elsif errors.is_a?(Array) && errors.all? { |e| e.is_a?(Hash) }
          errors
        else
          Array(errors).map { |error| format_single_error(error) }
        end

        if formatted_errors.empty? && message.present?
          formatted_errors << { code: "error", message: message }
        end

        render json: {
          data: nil,
          meta: {},
          errors: formatted_errors.presence || [ { code: "error", message: "An error occurred" } ]
        }, status: status
      end

      def render_paginated(collection, meta: {}, status: :ok, each_serializer: nil, **pagy_options)
        pagy, records = pagy(collection, **pagy_options)
        data = if each_serializer
          each_serializer.new(records).serializable_hash
        else
          records
        end

        render_success(
          data: data,
          meta: pagy_metadata(pagy).to_h.merge(meta),
          status: status
        )
      end

      private

      def format_single_error(error)
        if error.is_a?(Hash)
          {
            code: error[:code] || "error",
            field: error[:field],
            message: error[:message] || "An error occurred"
          }
        else
          {
            code: "error",
            message: error.to_s
          }
        end
      end

      def format_active_model_errors(errors)
        errors.map do |error|
          {
            code: error.type.to_s,
            field: error.attribute.to_s,
            message: error.full_message
          }
        end
      end
    end
  end
end
