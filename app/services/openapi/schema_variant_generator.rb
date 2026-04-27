# frozen_string_literal: true

require "fileutils"
require "yaml"

module Openapi
  class SchemaVariantGenerator
    HTTP_VERBS = %w[get post put patch delete options head trace].freeze
    INTERNAL_ACCESS_LEVELS = %w[public system_admin].freeze
    PUBLIC_ACCESS_LEVELS = %w[public].freeze

    class << self
      def source_path
        Rails.root.join("doc", "openapi.yaml")
      end

      def public_path
        Rails.root.join("public", "openapi_public.yaml")
      end

      def internal_path
        Rails.root.join("public", "openapi_internal.yaml")
      end
    end

    def initialize(source_path: self.class.source_path, public_path: self.class.public_path, internal_path: self.class.internal_path)
      @source_path = Pathname(source_path)
      @public_path = Pathname(public_path).sub_ext(".json")
      @internal_path = Pathname(internal_path).sub_ext(".json")
    end

    def call
      raise Errno::ENOENT, source_path.to_s unless source_path.exist?

      schema = YAML.safe_load(source_path.read, aliases: true)

      write_variant(public_path, filter_schema(schema, PUBLIC_ACCESS_LEVELS))
      write_variant(internal_path, filter_schema(schema, INTERNAL_ACCESS_LEVELS))
    end

    private

    attr_reader :source_path, :public_path, :internal_path

    def write_variant(path, schema)
      FileUtils.mkdir_p(path.dirname)
      path.write(JSON.pretty_generate(schema))
    end

    def filter_schema(schema, allowed_access_levels)
      is_public_variant = allowed_access_levels == PUBLIC_ACCESS_LEVELS

      filtered_paths = schema.fetch("paths", {}).each_with_object({}) do |(path, path_item), paths|
        path_item = path_item.deep_dup
        operation_entries = path_item.slice(*HTTP_VERBS)

        visible_operations = operation_entries.each_with_object({}) do |(verb, details), visible|
          # If building Public variant, skip only if explicitly marked as system_admin
          if is_public_variant
            next if details["x-access-level"] == "system_admin"
          end

          visible[verb] = details
        end

        next if visible_operations.empty?

        paths[path] = path_item.except(*HTTP_VERBS).merge(visible_operations)
      end

      schema.merge("paths" => filtered_paths)
    end
  end
end
