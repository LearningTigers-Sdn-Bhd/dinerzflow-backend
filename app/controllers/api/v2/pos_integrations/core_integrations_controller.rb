# frozen_string_literal: true

module Api
  module V2
    module PosIntegrations
      class CoreIntegrationsController < BaseController
        def health_check
          authorize @restaurant, :show?, policy_class: ::Restaurants::PosIntegrationPolicy

          is_connected = ::PosIntegrations::MainService.new(@pos_feature).ping

          if is_connected
            render_success(data: { is_connected: true, message: "Connection healthy." })
          else
            render_error(
              message: "Connection failed. Please check your configuration.",
              status: :service_unavailable
            )
          end
        end

        def sync_customers
          sync_type = params[:to] || "all"

          if sync_type == "delete"
            authorize @restaurant, :unsync?, policy_class: ::Restaurants::PosIntegrationPolicy

            # When unsyncing all, we also want to stop real-time synchronization
            begin
              ::PosIntegrations::MainService.new(@pos_feature).unsubscribe_webhook("customer_sync")
            rescue StandardError => e
              Rails.logger.warn "Failed to unsubscribe real-time during bulk unsync: #{e.message}"
            end

            ::PosIntegrations::UnsyncCustomersJob.perform_later(@restaurant.id)
            return render_success(data: { message: "Customer unsync process triggered successfully." })
          end

          authorize @restaurant, :sync?, policy_class: ::Restaurants::PosIntegrationPolicy

          case sync_type
          when "pull"
            ::PosIntegrations::SyncCustomersJob.perform_later(@restaurant.id)
          when "push"
            ::PosIntegrations::PushUnsyncedCustomersJob.perform_later(@restaurant.id)
          when "all"
            ::PosIntegrations::SyncCustomersJob.perform_later(@restaurant.id)
            ::PosIntegrations::PushUnsyncedCustomersJob.perform_later(@restaurant.id)
          else
            return render_error(message: "Invalid sync type. Must be push, pull, all, or delete.", status: :unprocessable_content)
          end

          render_success(data: { message: "Customer synchronization (#{sync_type}) triggered successfully." })
        end

        def toggle_webhooks
          authorize @restaurant, :sync?, policy_class: ::Restaurants::PosIntegrationPolicy
          enabled = params[:enabled]

          Rails.logger.info "Toggling webhooks for restaurant #{@restaurant.id}: #{enabled}"

          ::PosIntegrations::MainService.new(@pos_feature).update_webhooks_enabled(enabled)
          render_success(data: { message: "Webhooks #{enabled ? 'enabled' : 'disabled'} successfully." })
        end

        def subscribe_realtime
          authorize @restaurant, :sync?, policy_class: ::Restaurants::PosIntegrationPolicy
          feature = params[:feature] || "customer_sync"

          Rails.logger.info "Subscribing realtime for restaurant #{@restaurant.id}, feature: #{feature}"

          ::PosIntegrations::MainService.new(@pos_feature).subscribe_webhook(feature)
          render_success(data: { message: "Real-time synchronization for #{feature} enabled successfully." })
        rescue StandardError => e
          Rails.logger.error "Real-time sync subscription failed: #{e.message}\n#{e.backtrace.join("\n")}"
          render_error(message: "Failed to enable real-time sync: #{e.message}", status: :unprocessable_content)
        end

        def unsubscribe_realtime
          authorize @restaurant, :sync?, policy_class: ::Restaurants::PosIntegrationPolicy
          feature = params[:feature] || "customer_sync"

          Rails.logger.info "Unsubscribing realtime for restaurant #{@restaurant.id}, feature: #{feature}"

          ::PosIntegrations::MainService.new(@pos_feature).unsubscribe_webhook(feature)
          render_success(data: { message: "Real-time synchronization for #{feature} disabled successfully." })
        rescue StandardError => e
          Rails.logger.error "Real-time sync unsubscription failed: #{e.message}\n#{e.backtrace.join("\n")}"
          render_error(message: "Failed to disable real-time sync: #{e.message}", status: :unprocessable_content)
        end
      end
    end
  end
end
