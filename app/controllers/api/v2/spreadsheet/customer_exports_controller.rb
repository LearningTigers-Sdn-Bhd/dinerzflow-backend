# frozen_string_literal: true

require "stringio"

module Api
  module V2
    module Spreadsheet
      class CustomerExportsController < Api::V2::Restaurants::BaseController
        def index
          authorize Customer, policy_class: ::Restaurants::CustomerPolicy
          @exports = @restaurant.customer_spreadsheet_exports.order(created_at: :desc)

          render_success(data: Api::V2::Spreadsheet::CustomerExportSerializer.new(@exports).serializable_hash)
        end

        def create
          authorize Customer, policy_class: ::Restaurants::CustomerPolicy
          format = params[:format] || "xlsx"
          customers = @restaurant.customers.kept
          service = ::Customers::ExportService.new(customers, @restaurant.custom_labels)

          timestamp = Time.current.strftime("%Y%m%d%H%M%S")
          filename = "customers_export_#{timestamp}.#{format}"

          data = (format == "csv" ? service.generate_csv : service.generate_xlsx)
          content_type = (format == "csv" ? "text/csv" : "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet")

          export = @restaurant.customer_spreadsheet_exports.create!(filename: filename)
          export.file.attach(io: StringIO.new(data), filename: filename, content_type: content_type)

          send_data data, filename: filename, type: content_type, disposition: "attachment"
        end

        def show
          authorize Customer, policy_class: ::Restaurants::CustomerPolicy
          @export = @restaurant.customer_spreadsheet_exports.find(params[:id])

          format = params[:format] || "xlsx"

          if @export.file.attached? && @export.filename.ends_with?(".#{format}")
            send_data @export.file.download, filename: @export.filename, type: @export.file.content_type, disposition: "attachment"
          else
            customers = @restaurant.customers.kept
            service = ::Customers::ExportService.new(customers, @restaurant.custom_labels)
            data = (format == "csv" ? service.generate_csv : service.generate_xlsx)
            content_type = (format == "csv" ? "text/csv" : "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet")
            filename = "customers_export_#{@export.created_at.strftime("%Y%m%d%H%M%S")}.#{format}"
            send_data data, filename: filename, type: content_type, disposition: "attachment"
          end
        end
      end
    end
  end
end
