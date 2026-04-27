# frozen_string_literal: true

module Api
  module V2
    module Spreadsheet
      class CustomerImportValidationsController < Api::V2::Restaurants::BaseController
        def create
          authorize Customer, policy_class: ::Restaurants::CustomerPolicy
          file = params[:file]
          if file.nil?
            return render_error(message: "No file uploaded", status: :unprocessable_content)
          end

          begin
            service = ::Customers::ImportService.new(@restaurant)
            data = service.parse(file)

            if data.blank?
              return render_error(message: "Spreadsheet is empty or headers are missing.", status: :unprocessable_content)
            end

            result = service.validate(data)
            render_success(data: result)
          rescue StandardError => e
            Rails.logger.error("Import validation error: #{e.message}")
            Rails.logger.error(e.backtrace.join("\n"))
            render_error(message: "Error processing spreadsheet: #{e.message}", status: :internal_server_error)
          end
        end
      end
    end
  end
end
