# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Customers
        class ImportSpreadsheetsController < BaseController
          before_action :set_restaurant

          def validate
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
              render json: result
            rescue StandardError => e
              Rails.logger.error("Import validation error: #{e.message}")
              Rails.logger.error(e.backtrace.join("\n"))
              render_error(message: "Error processing spreadsheet: #{e.message}", status: :internal_server_error)
            end
          end

          def create
            authorize Customer, policy_class: ::Restaurants::CustomerPolicy

            action_type = params[:action_type] # save_all, save_selected, create_only
            new_entries = params[:new_entries] || []
            modify_entries = params[:modify_entries] || []
            selected_ids = params[:selected_ids] || []

            created_count = 0
            updated_count = 0

            Customer.transaction do
              # Handle New Entries (if not save_selected or if included in save_selected)
              if action_type != "save_selected" || params[:include_new]
                new_entries.each do |entry|
                  if create_customer(entry["data"])
                    created_count += 1
                  end
                end
              end

              # Handle Modified Entries
              modify_entries.each do |entry|
                should_update = case action_type
                when "save_all" then true
                when "save_selected" then selected_ids.include?(entry["id"])
                else false
                end

                if should_update
                  if update_customer(entry["id"], entry["data"])
                    updated_count += 1
                  end
                end
              end
            end

            render json: {
              success: true,
              created_count: created_count,
              updated_count: updated_count
            }
          end

          private

          def create_customer(data)
            customer = @restaurant.customers.new(
              name: data["Name"],
              email: data["Email"],
              phone: data["Phone"],
              gender: data["Gender"],
              age: data["Age"],
              birth_date: data["Birth Date"]
            )

            if customer.save
              update_custom_labels(customer, data)
              true
            else
              false
            end
          end

          def update_customer(public_id, data)
            customer = @restaurant.customers.find_by(public_id: public_id)
            return false unless customer

            if customer.update(
              name: data["Name"],
              email: data["Email"],
              phone: data["Phone"],
              gender: data["Gender"],
              age: data["Age"],
              birth_date: data["Birth Date"]
            )
              update_custom_labels(customer, data)
              true
            else
              false
            end
          end

          def update_custom_labels(customer, data)
            @restaurant.custom_labels.each do |cl|
              val = data[cl.label]
              next if val.nil?

              customer_label = customer.customer_labels.find_or_initialize_by(custom_label_id: cl.id)
              customer_label.update!(value: val)
            end
          end
        end
      end
    end
  end
end
