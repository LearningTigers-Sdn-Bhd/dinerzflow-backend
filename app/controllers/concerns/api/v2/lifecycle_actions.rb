# frozen_string_literal: true

module Api
  module V2
    module LifecycleActions
      extend ActiveSupport::Concern

      def archive
        if resource_for_lifecycle.respond_to?(:archive!)
          resource_for_lifecycle.archive!
          render_success(data: resource_for_lifecycle)
        else
          render_error(message: "Resource does not support archiving", status: :method_not_allowed)
        end
      end

      def restore
        if resource_for_lifecycle.respond_to?(:restore!)
          resource_for_lifecycle.restore!
          render_success(data: resource_for_lifecycle)
        else
          render_error(message: "Resource does not support restoration", status: :method_not_allowed)
        end
      end

      def purge
        resource_for_lifecycle.destroy!
        render_success(data: { id: resource_for_lifecycle.respond_to?(:public_id) ? resource_for_lifecycle.public_id : resource_for_lifecycle.id, purged: true })
      end

      private

      def resource_for_lifecycle
        # Controllers should define @resource or override this method
        instance_variable_get("@#{controller_name.singularize}") || @resource
      end
    end
  end
end
